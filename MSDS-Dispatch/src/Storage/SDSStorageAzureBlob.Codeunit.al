namespace SdsDispatch.Storage;

using SdsDispatch.Documents;
using SdsDispatch.Setup;
using System.Azure.Storage;
using System.Utilities;

codeunit 50546 "SDS Storage Azure Blob" implements "SDS File Storage"
{
    var
        NoStorageKeyErr: Label 'Azure Storage Key is not set up. Please configure it in the SDS Setup.', Comment = 'Error when trying to use Azure Blob Storage without a configured storage key.';
        NoContentErr: Label 'Document %1 has no content.', Comment = '%1 = SDS document entry number';
        BlobNameTok: Label 'sds-%1/%2-%3-%4', Locked = true;

    procedure Store(var SDSDocument: Record "SDS Document"; FileName: Text; var InStr: InStream)
    var
        SDSSetup: Record "SDS Setup";
        AbsBlobClient: Codeunit "ABS Blob Client";
        Response: Codeunit "ABS Operation Response";
        BlobName: Text;
        OldBlobPath: Text;
    begin
        SDSSetup.GetSetup();
        InitBlobClient(AbsBlobClient, SDSSetup);

        OldBlobPath := SDSDocument."External File Path";
        BlobName := BuildBlobName(SDSDocument, FileName);

        Response := AbsBlobClient.PutBlobBlockBlobStream(BlobName, InStr);
        if (not Response.IsSuccessful()) and IsContainerNotFoundError(Response) then begin
            EnsureContainerExists(SDSSetup);
            InStr.ResetPosition();
            Response := AbsBlobClient.PutBlobBlockBlobStream(BlobName, InStr);
        end;

        if not Response.IsSuccessful() then
            Error(Response.GetError());

        SDSDocument."External File Path" := CopyStr(BlobName, 1, MaxStrLen(SDSDocument."External File Path"));
        SDSDocument."File Name" := CopyStr(FileName, 1, MaxStrLen(SDSDocument."File Name"));
        Clear(SDSDocument."File Content");
        SDSDocument.Modify();

        if (OldBlobPath <> '') and (OldBlobPath <> BlobName) then
            DeleteBlobIgnoreNotFound(AbsBlobClient, OldBlobPath);
    end;

    procedure Retrieve(SDSDocument: Record "SDS Document"; var TempBlob: Codeunit "Temp Blob")
    var
        SDSSetup: Record "SDS Setup";
        AbsBlobClient: Codeunit "ABS Blob Client";
        Response: Codeunit "ABS Operation Response";
        BlobInStr: InStream;
        OutStr: OutStream;
    begin
        if SDSDocument."External File Path" = '' then
            Error(NoContentErr, SDSDocument."Entry No.");

        SDSSetup.GetSetup();
        InitBlobClient(AbsBlobClient, SDSSetup);
        Response := AbsBlobClient.GetBlobAsStream(SDSDocument."External File Path", BlobInStr);

        if not Response.IsSuccessful() then
            Error(Response.GetError());

        TempBlob.CreateOutStream(OutStr);
        CopyStream(OutStr, BlobInStr);
    end;

    procedure Exists(SDSDocument: Record "SDS Document"): Boolean
    var
        SDSSetup: Record "SDS Setup";
        AbsBlobClient: Codeunit "ABS Blob Client";
    begin
        if SDSDocument."External File Path" = '' then
            exit(false);

        SDSSetup.GetSetup();
        InitBlobClient(AbsBlobClient, SDSSetup);
        exit(AbsBlobClient.BlobExists(SDSDocument."External File Path"));
    end;

    procedure Remove(var SDSDocument: Record "SDS Document")
    var
        SDSSetup: Record "SDS Setup";
        AbsBlobClient: Codeunit "ABS Blob Client";
    begin
        if SDSDocument."External File Path" = '' then
            exit;

        SDSSetup.GetSetup();
        InitBlobClient(AbsBlobClient, SDSSetup);
        DeleteBlobIgnoreNotFound(AbsBlobClient, SDSDocument."External File Path");

        SDSDocument."File Name" := '';
        SDSDocument."External File Path" := '';
        SDSDocument.Modify();
    end;

    local procedure BuildBlobName(SDSDocument: Record "SDS Document"; FileName: Text): Text
    begin
        exit(StrSubstNo(BlobNameTok, SDSDocument."Entry No.", SDSDocument."Language Code", SDSDocument."Version No.", FileName));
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

    local procedure GetAuthorization(SDSSetup: Record "SDS Setup"): Interface "Storage Service Authorization"
    var
        StorageServiceAuth: Codeunit "Storage Service Authorization";
        SharedKey: SecretText;
    begin
        SDSSetup.TestField("Azure Storage Account");
        SDSSetup.TestField("Azure Blob Container");

        if not SDSSetup.GetAzureStorageKey(SharedKey) then
            Error(NoStorageKeyErr);

        exit(StorageServiceAuth.CreateSharedKey(SharedKey));
    end;

    local procedure InitBlobClient(var AbsBlobClient: Codeunit "ABS Blob Client"; SDSSetup: Record "SDS Setup")
    begin
        AbsBlobClient.Initialize(SDSSetup."Azure Storage Account", SDSSetup."Azure Blob Container", GetAuthorization(SDSSetup));

        if SDSSetup."Azure Blob Endpoint" <> '' then
            AbsBlobClient.SetBaseUrl(SDSSetup."Azure Blob Endpoint");
    end;

    local procedure EnsureContainerExists(SDSSetup: Record "SDS Setup")
    var
        AbsContainerClient: Codeunit "ABS Container Client";
        Response: Codeunit "ABS Operation Response";
    begin
        AbsContainerClient.Initialize(SDSSetup."Azure Storage Account", GetAuthorization(SDSSetup));

        if SDSSetup."Azure Blob Endpoint" <> '' then
            AbsContainerClient.SetBaseUrl(SDSSetup."Azure Blob Endpoint");

        Response := AbsContainerClient.CreateContainer(SDSSetup."Azure Blob Container");
        if (not Response.IsSuccessful()) and (not Response.GetError().Contains('409')) then
            Error(Response.GetError());
    end;
}
