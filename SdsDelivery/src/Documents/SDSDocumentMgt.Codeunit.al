namespace SdsDelivery.Documents;

using SdsDelivery.Delivery;
using SdsDelivery.Setup;
using SdsDelivery.Storage;
using System.Utilities;

codeunit 50520 "SDS Document Mgt"
{
    Permissions =
        tabledata "SDS Setup" = RM,
        tabledata "SDS Document" = RIM;

    var
        CannotActivateExpiredErr: Label 'Cannot activate an expired SDS document.', Comment = 'Error when trying to activate an SDS document whose Valid Until date is in the past.';
        NoFileAttachedErr: Label 'Cannot activate an SDS document without an attached PDF file.', Comment = 'Error when trying to activate an SDS document that has no stored file.';
        InvalidFileTypeErr: Label 'Only PDF files (.pdf) are allowed.', Comment = 'Error when uploading a file that does not have a .pdf extension.';
        EmptyFileErr: Label 'Cannot upload an empty file.', Comment = 'Error when uploading a 0-byte file.';
        InvalidPdfContentErr: Label 'The uploaded file is not a valid PDF document.', Comment = 'Error when a .pdf file does not start with the %PDF- signature.';
        FileTooLargeErr: Label 'File size exceeds the maximum allowed limit of %1 MB.', Comment = '%1 = Max File Size (MB)';
        UploadTitleLbl: Label 'Select SDS PDF File', Comment = 'Dialog title when uploading an SDS PDF file.';
        PdfFilterTok: Label 'PDF Files (*.pdf)|*.pdf', Locked = true;

    procedure Activate(var SDSDocument: Record "SDS Document")
    var
        OtherDoc: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        Storage: Interface "SDS File Storage";
        HasExistingItemDocs: Boolean;
    begin
        SDSDocument.TestField("Item No.");
        SDSDocument.TestField("Language Code");
        SDSDocument.TestField("Version No.");
        if IsExpired(SDSDocument) then
            Error(CannotActivateExpiredErr);

        Storage := SDSDocument."Storage Type";
        if not Storage.Exists(SDSDocument) then
            Error(NoFileAttachedErr);

        OtherDoc.SetRange("Item No.", SDSDocument."Item No.");
        OtherDoc.SetRange("Language Code", SDSDocument."Language Code");
        OtherDoc.SetFilter("Status", '%1|%2', OtherDoc.Status::Active, OtherDoc.Status::Expired);
        OtherDoc.SetFilter("Entry No.", '<>%1', SDSDocument."Entry No.");

        if OtherDoc.FindSet() then
            repeat
                SDSDeliveryMgt.SkipQueuedUpdatesForDocument(OtherDoc."Entry No.");
            until OtherDoc.Next() = 0;
        OtherDoc.ModifyAll(Status, OtherDoc.Status::Superseded);

        OtherDoc.SetRange("Language Code");
        OtherDoc.SetFilter("Status", '%1|%2', OtherDoc.Status::Active, OtherDoc.Status::Superseded);
        HasExistingItemDocs := not OtherDoc.IsEmpty();

        SDSDocument.Status := SDSDocument.Status::Active;
        SDSDocument.Modify();

        if HasExistingItemDocs then
            SDSDeliveryMgt.CreateUpdateDeliveries(SDSDocument);
    end;

    procedure IsExpired(SDSDocument: Record "SDS Document"): Boolean
    begin
        exit((SDSDocument."Valid Until" <> 0D) and (SDSDocument."Valid Until" < Today()));
    end;

    procedure IsExpiringSoon(SDSDocument: Record "SDS Document"): Boolean
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
        exit((SDSDocument."Valid Until" <> 0D) and (not IsExpired(SDSDocument)) and (SDSDocument."Valid Until" <= Today() + SDSSetup."Warning Days"));
    end;

    procedure FindActiveDocument(ItemNo: Code[20]; LanguageCode: Code[10]; var SDSDocument: Record "SDS Document"): Boolean
    var
        SDSSetup: Record "SDS Setup";
    begin
        if FindByLanguage(ItemNo, LanguageCode, SDSDocument) then
            exit(true)
        else begin
            SDSSetup.GetSetup();
            if (SDSSetup."Default Language Code" <> '') and (SDSSetup."Default Language Code" <> LanguageCode) then
                exit(FindByLanguage(ItemNo, SDSSetup."Default Language Code", SDSDocument));
        end;
        exit(false);
    end;

    local procedure FindByLanguage(ItemNo: Code[20]; LanguageCode: Code[10]; var SDSDocument: Record "SDS Document"): Boolean
    begin
        SDSDocument.Reset();
        SDSDocument.SetRange("Item No.", ItemNo);
        SDSDocument.SetRange("Language Code", LanguageCode);
        SDSDocument.SetRange(Status, SDSDocument.Status::Active);
        if SDSDocument.FindFirst() then
            exit(not IsExpired(SDSDocument));
        exit(false);
    end;

    procedure SaveFile(var SDSDocument: Record "SDS Document"; FileName: Text; var InStr: InStream)
    var
        SDSSetup: Record "SDS Setup";
        OldSDSDocument: Record "SDS Document";
        TempBlob: Codeunit "Temp Blob";
        Storage: Interface "SDS File Storage";
        OldStorage: Interface "SDS File Storage";
        OutStr: OutStream;
        BlobInStr: InStream;
    begin
        SDSDocument.TestField(Status, SDSDocument.Status::Draft);
        if not LowerCase(FileName).EndsWith('.pdf') then
            Error(InvalidFileTypeErr);

        SDSSetup.GetSetup();
        TempBlob.CreateOutStream(OutStr);
        CopyStream(OutStr, InStr);
        if TempBlob.Length() = 0 then
            Error(EmptyFileErr);
        if (SDSSetup."Max File Size (MB)" > 0) and (TempBlob.Length() > SDSSetup."Max File Size (MB)" * 1024 * 1024) then
            Error(FileTooLargeErr, SDSSetup."Max File Size (MB)");
        if not IsValidPdfHeader(TempBlob) then
            Error(InvalidPdfContentErr);

        OldSDSDocument.Copy(SDSDocument);
        SDSDocument."Storage Type" := SDSSetup."Storage Type";
        Storage := SDSDocument."Storage Type";
        TempBlob.CreateInStream(BlobInStr);
        Storage.Store(SDSDocument, FileName, BlobInStr);

        if (OldSDSDocument."Storage Type" <> SDSDocument."Storage Type") and
           (OldSDSDocument."Storage Type" <> OldSDSDocument."Storage Type"::External)
        then begin
            OldStorage := OldSDSDocument."Storage Type";
            if OldStorage.Exists(OldSDSDocument) then
                OldStorage.Remove(OldSDSDocument);
        end;
    end;

    procedure LoadFileToTempBlob(SDSDocument: Record "SDS Document"; var TempBlob: Codeunit "Temp Blob")
    var
        Storage: Interface "SDS File Storage";
    begin
        Storage := SDSDocument."Storage Type";
        if not Storage.Exists(SDSDocument) then
            Error(NoFileAttachedErr);

        Storage.Retrieve(SDSDocument, TempBlob);
    end;

    procedure UploadFile(var SDSDocument: Record "SDS Document")
    var
        InStr: InStream;
        FileName: Text;
    begin
        if not GuiAllowed() then exit;

        if not UploadIntoStream(UploadTitleLbl, '', PdfFilterTok, FileName, InStr) then
            exit;
        SaveFile(SDSDocument, FileName, InStr);
    end;

    procedure DownloadFile(SDSDocument: Record "SDS Document")
    var
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        FileName: Text;
    begin
        if not GuiAllowed() then exit;

        LoadFileToTempBlob(SDSDocument, TempBlob);
        TempBlob.CreateInStream(InStr);
        FileName := SDSDocument."File Name";
        DownloadFromStream(InStr, '', '', PdfFilterTok, FileName);
    end;

    procedure PreviewFile(SDSDocument: Record "SDS Document")
    var
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        FileName: Text;
    begin
        if not GuiAllowed() then exit;

        LoadFileToTempBlob(SDSDocument, TempBlob);
        TempBlob.CreateInStream(InStr);
        FileName := SDSDocument."File Name";

        if not FileName.ToLower().EndsWith('.pdf') then
            FileName += '.pdf';

        File.ViewFromStream(InStr, FileName, true);
    end;

    local procedure IsValidPdfHeader(var TempBlob: Codeunit "Temp Blob"): Boolean
    var
        HeaderInStr: InStream;
        ExpectedSignature: Text[5];
        ByteVal: Byte;
        i: Integer;
    begin
        if TempBlob.Length() < 5 then
            exit(false);

        ExpectedSignature := '%PDF-';
        TempBlob.CreateInStream(HeaderInStr);
        for i := 1 to 5 do begin
            if HeaderInStr.Read(ByteVal) <> 1 then
                exit(false);
            if ByteVal <> ExpectedSignature[i] then
                exit(false);
        end;
        exit(true);
    end;
}
