namespace MsdsDispatch.Storage;

using MsdsDispatch.Documents;
using MsdsDispatch.Setup;
using System.Azure.Storage;
using System.Utilities;

codeunit 50546 "MSDS Storage Azure Blob" implements "MSDS File Storage"
{
    var
        NoStorageKeyErr: Label 'Azure Storage Key is not set up. Please configure it in the MSDS Setup.', Comment = 'Error when trying to use Azure Blob Storage without a configured storage key.';
        NoContentErr: Label 'Document %1 has no content.', Comment = '%1 = MSDS document entry number';
        BlobNameTok: Label 'msds-%1/%2-%3-%4', Locked = true;

    procedure Store(var SDSVersion: Record "MSDS SDS Version"; FileName: Text; var InStr: InStream)
    var
        MSDSSetup: Record "MSDS Setup";
        AbsBlobClient: Codeunit "ABS Blob Client";
        Response: Codeunit "ABS Operation Response";
        BlobName: Text;
        OldBlobPath: Text;
    begin
        MSDSSetup.GetSetup();
        InitBlobClient(AbsBlobClient, MSDSSetup);

        OldBlobPath := SDSVersion."External File Path";
        BlobName := BuildBlobName(SDSVersion, FileName);

        Response := AbsBlobClient.PutBlobBlockBlobStream(BlobName, InStr);
        if (not Response.IsSuccessful()) and IsContainerNotFoundError(Response) then begin
            EnsureContainerExists(MSDSSetup);
            InStr.ResetPosition();
            Response := AbsBlobClient.PutBlobBlockBlobStream(BlobName, InStr);
        end;

        if not Response.IsSuccessful() then
            Error(Response.GetError());

        SDSVersion."External File Path" := CopyStr(BlobName, 1, MaxStrLen(SDSVersion."External File Path"));
        SDSVersion."File Name" := CopyStr(FileName, 1, MaxStrLen(SDSVersion."File Name"));
        Clear(SDSVersion."File Content");
        SDSVersion.Modify();

        if (OldBlobPath <> '') and (OldBlobPath <> BlobName) then
            DeleteBlobIgnoreNotFound(AbsBlobClient, OldBlobPath);
    end;

    procedure Retrieve(SDSVersion: Record "MSDS SDS Version"; var TempBlob: Codeunit "Temp Blob")
    var
        MSDSSetup: Record "MSDS Setup";
        AbsBlobClient: Codeunit "ABS Blob Client";
        Response: Codeunit "ABS Operation Response";
        BlobInStr: InStream;
        OutStr: OutStream;
    begin
        if SDSVersion."External File Path" = '' then
            Error(NoContentErr, SDSVersion."Entry No.");

        MSDSSetup.GetSetup();
        InitBlobClient(AbsBlobClient, MSDSSetup);
        Response := AbsBlobClient.GetBlobAsStream(SDSVersion."External File Path", BlobInStr);

        if not Response.IsSuccessful() then
            Error(Response.GetError());

        TempBlob.CreateOutStream(OutStr);
        CopyStream(OutStr, BlobInStr);
    end;

    procedure Exists(SDSVersion: Record "MSDS SDS Version"): Boolean
    var
        MSDSSetup: Record "MSDS Setup";
        AbsBlobClient: Codeunit "ABS Blob Client";
    begin
        if SDSVersion."External File Path" = '' then
            exit(false);

        MSDSSetup.GetSetup();
        InitBlobClient(AbsBlobClient, MSDSSetup);
        exit(AbsBlobClient.BlobExists(SDSVersion."External File Path"));
    end;

    procedure Remove(var SDSVersion: Record "MSDS SDS Version")
    var
        MSDSSetup: Record "MSDS Setup";
        AbsBlobClient: Codeunit "ABS Blob Client";
    begin
        if SDSVersion."External File Path" = '' then
            exit;

        MSDSSetup.GetSetup();
        InitBlobClient(AbsBlobClient, MSDSSetup);
        DeleteBlobIgnoreNotFound(AbsBlobClient, SDSVersion."External File Path");

        SDSVersion."File Name" := '';
        SDSVersion."External File Path" := '';
        SDSVersion.Modify();
    end;

    local procedure BuildBlobName(SDSVersion: Record "MSDS SDS Version"; FileName: Text): Text
    begin
        exit(StrSubstNo(BlobNameTok, SDSVersion."Entry No.", SDSVersion."Language Code", SDSVersion."Version No.", FileName));
    end;

    local procedure IsContainerNotFoundError(Response: Codeunit "ABS Operation Response"): Boolean
    var
        ErrorText: Text;
    begin
        ErrorText := Response.GetError();
        exit(ErrorText.Contains('ContainerNotFound') or ErrorText.Contains('404'));
    end;

    local procedure DeleteBlobIgnoreNotFound(var AbsBlobClient: Codeunit "ABS Blob Client"; BlobPath: Text)
    var
        Response: Codeunit "ABS Operation Response";
    begin
        Response := AbsBlobClient.DeleteBlob(BlobPath);
        if (not Response.IsSuccessful()) and (not Response.GetError().Contains('404')) then
            Error(Response.GetError());
    end;

    local procedure GetAuthorization(MSDSSetup: Record "MSDS Setup"): Interface "Storage Service Authorization"
    var
        StorageServiceAuth: Codeunit "Storage Service Authorization";
        SharedKey: SecretText;
    begin
        MSDSSetup.TestField("Azure Storage Account");
        MSDSSetup.TestField("Azure Blob Container");

        if not MSDSSetup.GetAzureStorageKey(SharedKey) then
            Error(NoStorageKeyErr);

        exit(StorageServiceAuth.CreateSharedKey(SharedKey));
    end;

    local procedure InitBlobClient(var AbsBlobClient: Codeunit "ABS Blob Client"; MSDSSetup: Record "MSDS Setup")
    begin
        AbsBlobClient.Initialize(MSDSSetup."Azure Storage Account", MSDSSetup."Azure Blob Container", GetAuthorization(MSDSSetup));

        if MSDSSetup."Azure Blob Endpoint" <> '' then
            AbsBlobClient.SetBaseUrl(MSDSSetup."Azure Blob Endpoint");
    end;

    local procedure EnsureContainerExists(MSDSSetup: Record "MSDS Setup")
    var
        AbsContainerClient: Codeunit "ABS Container Client";
        Response: Codeunit "ABS Operation Response";
    begin
        AbsContainerClient.Initialize(MSDSSetup."Azure Storage Account", GetAuthorization(MSDSSetup));

        if MSDSSetup."Azure Blob Endpoint" <> '' then
            AbsContainerClient.SetBaseUrl(MSDSSetup."Azure Blob Endpoint");

        Response := AbsContainerClient.CreateContainer(MSDSSetup."Azure Blob Container");
        if (not Response.IsSuccessful()) and (not Response.GetError().Contains('409')) then
            Error(Response.GetError());
    end;
}
