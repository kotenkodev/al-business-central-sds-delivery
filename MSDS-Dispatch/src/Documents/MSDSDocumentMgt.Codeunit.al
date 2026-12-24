namespace MsdsDispatch.Documents;

using MsdsDispatch.Dispatch;
using MsdsDispatch.Setup;
using MsdsDispatch.Storage;
using System.Utilities;

codeunit 50520 "MSDS Document Mgt"
{
    InherentPermissions = X;
    InherentEntitlements = X;
    Permissions =
        tabledata "MSDS Setup" = RM,
        tabledata "MSDS Document" = RIM;

    var
        CannotActivateExpiredErr: Label 'Cannot activate an expired MSDS document.', Comment = 'Error when trying to activate an MSDS document whose Valid Until date is in the past.';
        CannotActivateStatusErr: Label 'A document with status %1 cannot be activated. Only Draft and Expired documents can.', Comment = '%1 = Status';
        OlderRevisionErr: Label 'The revision date %1 is earlier than %2, the revision date of version %3 that this document would replace.', Comment = '%1 = Revision Date of the document, %2 = Revision Date of the replaced document, %3 = Version No. of the replaced document';
        NoFileAttachedErr: Label 'Cannot activate an MSDS document without an attached PDF file.', Comment = 'Error when trying to activate an MSDS document that has no stored file.';
        InvalidFileTypeErr: Label 'Only PDF files (.pdf) are allowed.', Comment = 'Error when uploading a file that does not have a .pdf extension.';
        EmptyFileErr: Label 'Cannot upload an empty file.', Comment = 'Error when uploading a 0-byte file.';
        InvalidPdfContentErr: Label 'The uploaded file is not a valid PDF document.', Comment = 'Error when a .pdf file does not start with the %PDF- signature.';
        FileTooLargeErr: Label 'File size exceeds the maximum allowed limit of %1 MB.', Comment = '%1 = Max File Size (MB)';
        UploadTitleLbl: Label 'Select MSDS PDF File', Comment = 'Dialog title when uploading an MSDS PDF file.';
        PdfFilterTok: Label 'PDF Files (*.pdf)|*.pdf', Locked = true;
        ActivateSendsUpdatesTxt: Label 'Activating this document sends the updated Safety Data Sheet of item %1 to %2 customers who received the item in the last 12 months.', Comment = '%1 = Item No., %2 = number of customers';
        ActivateRetriesTxt: Label 'Failed dispatches that wait for this document and will be retried: %1.', Comment = '%1 = number of dispatches';
        ContinueQst: Label '%1\\Do you want to continue?', Comment = '%1 = what activating the document does';

    /// <summary>
    /// Returns false when the user cancels: the document then stays as it was and no update is sent.
    /// </summary>
    procedure ActivateWithConfirmation(var MSDSDocument: Record "MSDS Document"): Boolean
    var
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        RecipientCount: Integer;
        WaitingCount: Integer;
        EffectText: Text;
    begin
        CheckCanActivate(MSDSDocument);
        if GuiAllowed() then begin
            if HasOtherItemDocuments(MSDSDocument) then
                RecipientCount := MSDSDispatchMgt.CountUpdateRecipients(MSDSDocument);
            if RecipientCount > 0 then
                EffectText := StrSubstNo(ActivateSendsUpdatesTxt, MSDSDocument."Item No.", RecipientCount);

            WaitingCount := MSDSDispatchMgt.CountDispatchesWaitingForDocument(MSDSDocument);
            if WaitingCount > 0 then begin
                if EffectText <> '' then
                    EffectText += '\\';
                EffectText += StrSubstNo(ActivateRetriesTxt, WaitingCount);
            end;

            if EffectText <> '' then
                if not Confirm(StrSubstNo(ContinueQst, EffectText), false) then
                    exit(false);
        end;
        Activate(MSDSDocument);
        exit(true);
    end;

    procedure Activate(var MSDSDocument: Record "MSDS Document")
    var
        OtherDoc: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        HasExistingItemDocs: Boolean;
    begin
        CheckCanActivate(MSDSDocument);

        // The first document of an item replaces nothing, so it sends no updates.
        HasExistingItemDocs := HasOtherItemDocuments(MSDSDocument);

        OtherDoc.SetRange("Item No.", MSDSDocument."Item No.");
        OtherDoc.SetRange("Language Code", MSDSDocument."Language Code");
        OtherDoc.SetFilter("Status", '%1|%2', OtherDoc.Status::Active, OtherDoc.Status::Expired);
        OtherDoc.SetFilter("Entry No.", '<>%1', MSDSDocument."Entry No.");
        OtherDoc.SetLoadFields("Entry No.", Status);

        if OtherDoc.FindSet() then
            repeat
                MSDSDispatchMgt.SkipQueuedUpdatesForDocument(OtherDoc."Entry No.");
            until OtherDoc.Next() = 0;
        OtherDoc.ModifyAll(Status, OtherDoc.Status::Superseded);

        MSDSDocument.Status := MSDSDocument.Status::Active;
        MSDSDocument."Activated By" := CopyStr(UserId(), 1, MaxStrLen(MSDSDocument."Activated By"));
        MSDSDocument."Activated At" := CurrentDateTime();
        MSDSDocument.Modify();

        if HasExistingItemDocs then
            MSDSDispatchMgt.CreateUpdateDispatches(MSDSDocument);
        MSDSDispatchMgt.RetryDispatchesWaitingForDocument(MSDSDocument);
    end;

    local procedure CheckCanActivate(MSDSDocument: Record "MSDS Document")
    var
        ReplacedDocument: Record "MSDS Document";
        Storage: Interface "MSDS File Storage";
    begin
        if not (MSDSDocument.Status in [MSDSDocument.Status::Draft, MSDSDocument.Status::Expired]) then
            Error(CannotActivateStatusErr, MSDSDocument.Status);
        MSDSDocument.TestField("Item No.");
        MSDSDocument.TestField("Language Code");
        MSDSDocument.TestField("Version No.");
        MSDSDocument.TestField("Revision Date");
        if IsExpired(MSDSDocument) then
            Error(CannotActivateExpiredErr);

        ReplacedDocument.SetRange("Item No.", MSDSDocument."Item No.");
        ReplacedDocument.SetRange("Language Code", MSDSDocument."Language Code");
        ReplacedDocument.SetFilter(Status, '%1|%2', ReplacedDocument.Status::Active, ReplacedDocument.Status::Expired);
        ReplacedDocument.SetFilter("Entry No.", '<>%1', MSDSDocument."Entry No.");
        ReplacedDocument.SetFilter("Revision Date", '>%1', MSDSDocument."Revision Date");
        ReplacedDocument.SetLoadFields("Revision Date", "Version No.");
        if ReplacedDocument.FindFirst() then
            Error(OlderRevisionErr, MSDSDocument."Revision Date", ReplacedDocument."Revision Date", ReplacedDocument."Version No.");

        Storage := MSDSDocument."Storage Type";
        if not Storage.Exists(MSDSDocument) then
            Error(NoFileAttachedErr);
    end;

    local procedure HasOtherItemDocuments(MSDSDocument: Record "MSDS Document"): Boolean
    var
        OtherDoc: Record "MSDS Document";
    begin
        OtherDoc.SetRange("Item No.", MSDSDocument."Item No.");
        OtherDoc.SetFilter(Status, '%1|%2|%3', OtherDoc.Status::Active, OtherDoc.Status::Expired, OtherDoc.Status::Superseded);
        OtherDoc.SetFilter("Entry No.", '<>%1', MSDSDocument."Entry No.");
        exit(not OtherDoc.IsEmpty());
    end;

    procedure IsExpired(MSDSDocument: Record "MSDS Document"): Boolean
    begin
        exit((MSDSDocument."Valid Until" <> 0D) and (MSDSDocument."Valid Until" < Today()));
    end;

    procedure IsExpiringSoon(MSDSDocument: Record "MSDS Document"): Boolean
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        exit((MSDSDocument."Valid Until" <> 0D) and (not IsExpired(MSDSDocument)) and (MSDSDocument."Valid Until" <= Today() + MSDSSetup."Warning Days"));
    end;

    procedure FindActiveDocument(ItemNo: Code[20]; LanguageCode: Code[10]; var MSDSDocument: Record "MSDS Document"): Boolean
    begin
        // No fallback to another language: REACH requires the language of the country of delivery.
        if LanguageCode = '' then
            exit(false);

        MSDSDocument.Reset();
        MSDSDocument.SetRange("Item No.", ItemNo);
        MSDSDocument.SetRange("Language Code", LanguageCode);
        MSDSDocument.SetRange(Status, MSDSDocument.Status::Active);
        if MSDSDocument.FindFirst() then
            exit(not IsExpired(MSDSDocument));
        exit(false);
    end;

    procedure FindActiveDocuments(ItemNos: List of [Code[20]]; LanguageCode: Code[10]; var TempMSDSDocument: Record "MSDS Document" temporary)
    var
        MSDSDocument: Record "MSDS Document";
        ItemFilter: Text;
        ItemNoText: Text;
        ItemNo: Code[20];
    begin
        TempMSDSDocument.Reset();
        TempMSDSDocument.DeleteAll();

        if (LanguageCode = '') or (ItemNos.Count() = 0) then
            exit;

        foreach ItemNo in ItemNos do begin
            ItemNoText := ItemNo;
            if ItemFilter <> '' then
                ItemFilter += '|';
            ItemFilter += '''' + ItemNoText.Replace('''', '''''') + '''';
        end;

        MSDSDocument.SetRange("Language Code", LanguageCode);
        MSDSDocument.SetRange(Status, MSDSDocument.Status::Active);
        MSDSDocument.SetFilter("Item No.", ItemFilter);
        MSDSDocument.SetLoadFields("Entry No.", "Item No.", Status, "Version No.", "File Name", "Valid Until");
        if MSDSDocument.FindSet() then
            repeat
                if not IsExpired(MSDSDocument) then begin
                    TempMSDSDocument.Init();
                    TempMSDSDocument."Entry No." := MSDSDocument."Entry No.";
                    TempMSDSDocument."Item No." := MSDSDocument."Item No.";
                    TempMSDSDocument."Language Code" := LanguageCode;
                    TempMSDSDocument.Status := MSDSDocument.Status;
                    TempMSDSDocument."Version No." := MSDSDocument."Version No.";
                    TempMSDSDocument."File Name" := MSDSDocument."File Name";
                    TempMSDSDocument."Valid Until" := MSDSDocument."Valid Until";
                    TempMSDSDocument.Insert();
                end;
            until MSDSDocument.Next() = 0;
    end;

    procedure SaveFile(var MSDSDocument: Record "MSDS Document"; FileName: Text; var InStr: InStream)
    var
        MSDSSetup: Record "MSDS Setup";
        OldMSDSDocument: Record "MSDS Document";
        TempBlob: Codeunit "Temp Blob";
        Storage: Interface "MSDS File Storage";
        OldStorage: Interface "MSDS File Storage";
        OutStr: OutStream;
        BlobInStr: InStream;
    begin
        MSDSDocument.TestField(Status, MSDSDocument.Status::Draft);
        if not LowerCase(FileName).EndsWith('.pdf') then
            Error(InvalidFileTypeErr);

        MSDSSetup.GetSetup();
        TempBlob.CreateOutStream(OutStr);
        CopyStream(OutStr, InStr);
        if TempBlob.Length() = 0 then
            Error(EmptyFileErr);
        if (MSDSSetup."Max File Size (MB)" > 0) and (TempBlob.Length() > MSDSSetup."Max File Size (MB)" * 1024 * 1024) then
            Error(FileTooLargeErr, MSDSSetup."Max File Size (MB)");
        if not IsValidPdfHeader(TempBlob) then
            Error(InvalidPdfContentErr);

        OldMSDSDocument.Copy(MSDSDocument);
        MSDSDocument."Storage Type" := MSDSSetup."Storage Type";
        Storage := MSDSDocument."Storage Type";
        TempBlob.CreateInStream(BlobInStr);
        Storage.Store(MSDSDocument, FileName, BlobInStr);

        if (OldMSDSDocument."Storage Type" <> MSDSDocument."Storage Type") and
           (OldMSDSDocument."Storage Type" <> OldMSDSDocument."Storage Type"::External)
        then begin
            OldStorage := OldMSDSDocument."Storage Type";
            if OldStorage.Exists(OldMSDSDocument) then
                OldStorage.Remove(OldMSDSDocument);
        end;
    end;

    procedure LoadFileToTempBlob(MSDSDocument: Record "MSDS Document"; var TempBlob: Codeunit "Temp Blob")
    var
        Storage: Interface "MSDS File Storage";
    begin
        if (MSDSDocument."Storage Type" = MSDSDocument."Storage Type"::Blob) and (not MSDSDocument."File Content".HasValue()) then
            MSDSDocument.CalcFields("File Content");

        Storage := MSDSDocument."Storage Type";
        if not Storage.Exists(MSDSDocument) then
            Error(NoFileAttachedErr);

        Storage.Retrieve(MSDSDocument, TempBlob);
    end;

    procedure UploadFile(var MSDSDocument: Record "MSDS Document")
    var
        InStr: InStream;
        FileName: Text;
    begin
        if not GuiAllowed() then
            exit;

        if not UploadIntoStream(UploadTitleLbl, '', PdfFilterTok, FileName, InStr) then
            exit;
        SaveFile(MSDSDocument, FileName, InStr);
    end;

    procedure DownloadFile(MSDSDocument: Record "MSDS Document")
    var
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        FileName: Text;
    begin
        if not GuiAllowed() then
            exit;

        LoadFileToTempBlob(MSDSDocument, TempBlob);
        TempBlob.CreateInStream(InStr);
        FileName := MSDSDocument."File Name";
        DownloadFromStream(InStr, '', '', PdfFilterTok, FileName);
    end;

    procedure PreviewFile(MSDSDocument: Record "MSDS Document")
    var
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        FileName: Text;
    begin
        if not GuiAllowed() then
            exit;

        LoadFileToTempBlob(MSDSDocument, TempBlob);
        TempBlob.CreateInStream(InStr);
        FileName := MSDSDocument."File Name";

        if not FileName.ToLower().EndsWith('.pdf') then
            FileName += '.pdf';

        File.ViewFromStream(InStr, FileName, true);
    end;

    procedure SetLockedItemFilter(var MSDSDocument: Record "MSDS Document"; ItemNo: Code[20])
    var
        CurrentFilterGroup: Integer;
    begin
        CurrentFilterGroup := MSDSDocument.FilterGroup();
        MSDSDocument.FilterGroup(LockedItemFilterGroup());
        MSDSDocument.SetRange("Item No.", ItemNo);
        MSDSDocument.FilterGroup(CurrentFilterGroup);
    end;

    procedure GetLockedItemNo(var MSDSDocument: Record "MSDS Document") ItemNo: Code[20]
    var
        CurrentFilterGroup: Integer;
    begin
        CurrentFilterGroup := MSDSDocument.FilterGroup();
        MSDSDocument.FilterGroup(LockedItemFilterGroup());
        if MSDSDocument.GetFilter("Item No.") <> '' then
            ItemNo := MSDSDocument.GetRangeMin("Item No.");
        MSDSDocument.FilterGroup(CurrentFilterGroup);
    end;

    // The filter group of the page's own table view: the user cannot see or remove its filters.
    local procedure LockedItemFilterGroup(): Integer
    begin
        exit(2);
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
