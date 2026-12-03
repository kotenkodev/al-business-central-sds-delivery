namespace SdsDelivery.Storage;

using SdsDelivery.Documents;
using System.Utilities;
using SdsDelivery.Setup;
using System.Azure.Storage;

codeunit 50546 "SDS Storage Azure Blob" implements "SDS File Storage"
{
    var
        NoStorageKeyErr: Label 'Azure Storage Key is not set up. Please configure it in the SDS Setup.', Comment = 'Error when trying to use Azure Blob Storage without a configured storage key.';
        NoContentErr: Label 'Document %1 has no content.', Comment = '%1 = SDS document entry number';

    procedure Store(var SDSDocument: Record "SDS Document"; FileName: Text; var InStr: InStream)
    var
        SDSSetup: Record "SDS Setup";
        BlobName: Text;
        AbsBlobClient: Codeunit "ABS Blob Client";
        Response: Codeunit "ABS Operation Response";
    begin
        SDSSetup.GetSetup();
        EnsureContainerExists(SDSSetup);

        BlobName := BuildBlobName(SDSDocument, FileName);

        InitBlobClient(AbsBlobClient);

        Response := AbsBlobClient.PutBlobBlockBlobStream(BlobName, InStr);
        if not Response.IsSuccessful() then
            Error(Response.GetError());

        SDSDocument."External File Path" := CopyStr(BlobName, 1, MaxStrLen(SDSDocument."External File Path"));
        SDSDocument."File Name" := CopyStr(FileName, 1, MaxStrLen(SDSDocument."File Name"));
        Clear(SDSDocument."File Content");
        SDSDocument.Modify();
    end;

    procedure Retrieve(SDSDocument: Record "SDS Document"; var TempBlob: Codeunit "Temp Blob")
    var
        BlobInStr: InStream;
        OutStr: OutStream;
        AbsBlobClient: Codeunit "ABS Blob Client";
        Response: Codeunit "ABS Operation Response";
    begin
        if SDSDocument."External File Path" = '' then
            Error(NoContentErr, SDSDocument."Entry No.");

        InitBlobClient(AbsBlobClient);
        Response := AbsBlobClient.GetBlobAsStream(SDSDocument."External File Path", BlobInStr);

        if not Response.IsSuccessful() then
            Error(Response.GetError());

        TempBlob.CreateOutStream(OutStr);
        CopyStream(OutStr, BlobInStr);
    end;

    procedure Exists(SDSDocument: Record "SDS Document"): Boolean
    var
        AbsBlobClient: Codeunit "ABS Blob Client";
    begin
        if SDSDocument."External File Path" = '' then
            exit(false);

        InitBlobClient(AbsBlobClient);
        exit(AbsBlobClient.BlobExists(SDSDocument."External File Path"));
    end;

    procedure Remove(var SDSDocument: Record "SDS Document")
    var
        AbsBlobClient: Codeunit "ABS Blob Client";
        Response: Codeunit "ABS Operation Response";
    begin
        if SDSDocument."External File Path" = '' then
            exit;

        InitBlobClient(AbsBlobClient);
        Response := AbsBlobClient.DeleteBlob(SDSDocument."External File Path");
        if not Response.IsSuccessful() and (not Response.GetError().Contains('404')) then
            Error(Response.GetError());

        SDSDocument."File Name" := '';
        SDSDocument."External File Path" := '';
        Clear(SDSDocument."File Content");
        SDSDocument.Modify();
    end;



    local procedure BuildBlobName(SDSDocument: Record "SDS Document"; FileName: Text): Text
    var
        BlobName: Text;
    begin
        if SDSDocument."External File Path" <> '' then
            exit(SDSDocument."External File Path");

        BlobName := StrSubstNo('sds-%1/%2-%3-%4', Format(SDSDocument."Entry No."), Format(SDSDocument."Language Code"), Format(SDSDocument."Version No."), FileName);

        exit(BlobName);
    end;

    local procedure GetAuthorization(): Interface "Storage Service Authorization"
    var
        SDSSetup: Record "SDS Setup";
        SharedKey: SecretText;
        StorageServiceAuth: Codeunit "Storage Service Authorization";
    begin
        SDSSetup.GetSetup();
        SDSSetup.TestField("Azure Storage Account");
        SDSSetup.TestField("Azure Blob Container");

        if not SDSSetup.GetAzureStorageKey(SharedKey) then
            Error(NoStorageKeyErr);

        exit(StorageServiceAuth.CreateSharedKey(SharedKey));
    end;

    local procedure InitBlobClient(var AbsBlobClient: Codeunit "ABS Blob Client")
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
        AbsBlobClient.Initialize(SDSSetup."Azure Storage Account", SDSSetup."Azure Blob Container", GetAuthorization());

        if SDSSetup."Azure Blob Endpoint" <> '' then
            AbsBlobClient.SetBaseUrl(SDSSetup."Azure Blob Endpoint");
    end;

    local procedure EnsureContainerExists(SDSSetup: Record "SDS Setup")
    var
        Response: Codeunit "ABS Operation Response";
        AbsContainerClient: Codeunit "ABS Container Client";
    begin
        AbsContainerClient.Initialize(SDSSetup."Azure Storage Account", GetAuthorization());

        if SDSSetup."Azure Blob Endpoint" <> '' then
            AbsContainerClient.SetBaseUrl(SDSSetup."Azure Blob Endpoint");

        Response := AbsContainerClient.CreateContainer(SDSSetup."Azure Blob Container");
        if (not Response.IsSuccessful()) and (not Response.GetError().Contains('409'))
        then
            Error(Response.GetError());
    end;
}
