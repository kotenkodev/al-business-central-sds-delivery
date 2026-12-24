namespace MsdsDispatch.Documents;

using Microsoft.Inventory.Item;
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
        tabledata "MSDS Item SDS" = R,
        tabledata "MSDS SDS Version" = RIM;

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
        ActivateSendsUpdatesTxt: Label 'Activating this document sends the updated Safety Data Sheet %1 to %2 customers who received its items in the last 12 months.', Comment = '%1 = SDS No., %2 = number of customers';
        ActivateRetriesTxt: Label 'Failed dispatches that wait for this document and will be retried: %1.', Comment = '%1 = number of dispatches';
        NoSDSTxt: Label 'No SDS', Comment = 'State of an item that needs a Safety Data Sheet but has none';
        NoActiveVersionTxt: Label 'Not active: %1', Comment = '%1 = list of SDS numbers';
        NoCommonLanguageTxt: Label 'No common language', Comment = 'State of an item whose Safety Data Sheets have active versions, but not in the same language';
        ContinueQst: Label '%1\\Do you want to continue?', Comment = '%1 = what activating the document does';

    /// <summary>
    /// Returns false when the user cancels: the document then stays as it was and no update is sent.
    /// </summary>
    procedure ActivateWithConfirmation(var SDSVersion: Record "MSDS SDS Version"): Boolean
    var
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        RecipientCount: Integer;
        WaitingCount: Integer;
        EffectText: Text;
    begin
        CheckCanActivate(SDSVersion);
        if GuiAllowed() then begin
            if HasOtherVersions(SDSVersion) then
                RecipientCount := MSDSDispatchMgt.CountUpdateRecipients(SDSVersion);
            if RecipientCount > 0 then
                EffectText := StrSubstNo(ActivateSendsUpdatesTxt, SDSVersion."SDS No.", RecipientCount);

            WaitingCount := MSDSDispatchMgt.CountDispatchesWaitingForDocument(SDSVersion);
            if WaitingCount > 0 then begin
                if EffectText <> '' then
                    EffectText += '\\';
                EffectText += StrSubstNo(ActivateRetriesTxt, WaitingCount);
            end;

            if EffectText <> '' then
                if not Confirm(StrSubstNo(ContinueQst, EffectText), false) then
                    exit(false);
        end;
        Activate(SDSVersion);
        exit(true);
    end;

    procedure Activate(var SDSVersion: Record "MSDS SDS Version")
    var
        OtherDoc: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        HasEarlierVersions: Boolean;
    begin
        CheckCanActivate(SDSVersion);

        // The first version of an SDS replaces nothing, so it sends no updates.
        HasEarlierVersions := HasOtherVersions(SDSVersion);

        OtherDoc.SetRange("SDS No.", SDSVersion."SDS No.");
        OtherDoc.SetRange("Language Code", SDSVersion."Language Code");
        OtherDoc.SetFilter("Status", '%1|%2', OtherDoc.Status::Active, OtherDoc.Status::Expired);
        OtherDoc.SetFilter("Entry No.", '<>%1', SDSVersion."Entry No.");
        OtherDoc.SetLoadFields("Entry No.", Status);

        if OtherDoc.FindSet() then
            repeat
                MSDSDispatchMgt.SkipQueuedUpdatesForDocument(OtherDoc."Entry No.");
            until OtherDoc.Next() = 0;
        OtherDoc.ModifyAll(Status, OtherDoc.Status::Superseded);

        SDSVersion.Status := SDSVersion.Status::Active;
        SDSVersion."Activated By" := CopyStr(UserId(), 1, MaxStrLen(SDSVersion."Activated By"));
        SDSVersion."Activated At" := CurrentDateTime();
        SDSVersion.Modify();

        if HasEarlierVersions then
            MSDSDispatchMgt.CreateUpdateDispatches(SDSVersion);
        MSDSDispatchMgt.RetryDispatchesWaitingForDocument(SDSVersion);
    end;

    local procedure CheckCanActivate(SDSVersion: Record "MSDS SDS Version")
    var
        ReplacedDocument: Record "MSDS SDS Version";
        Storage: Interface "MSDS File Storage";
    begin
        if not (SDSVersion.Status in [SDSVersion.Status::Draft, SDSVersion.Status::Expired]) then
            Error(CannotActivateStatusErr, SDSVersion.Status);
        SDSVersion.TestField("SDS No.");
        SDSVersion.TestField("Language Code");
        SDSVersion.TestField("Version No.");
        SDSVersion.TestField("Revision Date");
        if IsExpired(SDSVersion) then
            Error(CannotActivateExpiredErr);

        ReplacedDocument.SetRange("SDS No.", SDSVersion."SDS No.");
        ReplacedDocument.SetRange("Language Code", SDSVersion."Language Code");
        ReplacedDocument.SetFilter(Status, '%1|%2', ReplacedDocument.Status::Active, ReplacedDocument.Status::Expired);
        ReplacedDocument.SetFilter("Entry No.", '<>%1', SDSVersion."Entry No.");
        ReplacedDocument.SetFilter("Revision Date", '>%1', SDSVersion."Revision Date");
        ReplacedDocument.SetLoadFields("Revision Date", "Version No.");
        if ReplacedDocument.FindFirst() then
            Error(OlderRevisionErr, SDSVersion."Revision Date", ReplacedDocument."Revision Date", ReplacedDocument."Version No.");

        Storage := SDSVersion."Storage Type";
        if not Storage.Exists(SDSVersion) then
            Error(NoFileAttachedErr);
    end;

    local procedure HasOtherVersions(SDSVersion: Record "MSDS SDS Version"): Boolean
    var
        OtherDoc: Record "MSDS SDS Version";
    begin
        OtherDoc.SetRange("SDS No.", SDSVersion."SDS No.");
        OtherDoc.SetFilter(Status, '%1|%2|%3', OtherDoc.Status::Active, OtherDoc.Status::Expired, OtherDoc.Status::Superseded);
        OtherDoc.SetFilter("Entry No.", '<>%1', SDSVersion."Entry No.");
        exit(not OtherDoc.IsEmpty());
    end;

    procedure IsExpired(SDSVersion: Record "MSDS SDS Version"): Boolean
    begin
        exit((SDSVersion."Valid Until" <> 0D) and (SDSVersion."Valid Until" < Today()));
    end;

    procedure IsExpiringSoon(SDSVersion: Record "MSDS SDS Version"): Boolean
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        exit((SDSVersion."Valid Until" <> 0D) and (not IsExpired(SDSVersion)) and (SDSVersion."Valid Until" <= Today() + MSDSSetup."Warning Days"));
    end;

    procedure FindActiveVersion(SDSNo: Code[20]; LanguageCode: Code[10]; var SDSVersion: Record "MSDS SDS Version"): Boolean
    begin
        // No fallback to another language: REACH requires the language of the country of delivery.
        if LanguageCode = '' then
            exit(false);

        SDSVersion.Reset();
        SDSVersion.SetRange("SDS No.", SDSNo);
        SDSVersion.SetRange("Language Code", LanguageCode);
        SDSVersion.SetRange(Status, SDSVersion.Status::Active);
        if SDSVersion.FindFirst() then
            exit(not IsExpired(SDSVersion));
        exit(false);
    end;

    /// <summary>
    /// Returns the SDS of each item. An item without an SDS gets one record with an empty SDS No.
    /// </summary>
    procedure FindItemSDS(ItemNos: List of [Code[20]]; var TempItemSDS: Record "MSDS Item SDS" temporary)
    var
        ItemSDS: Record "MSDS Item SDS";
        ItemNo: Code[20];
    begin
        TempItemSDS.Reset();
        TempItemSDS.DeleteAll();
        if ItemNos.Count() = 0 then
            exit;

        ItemSDS.SetFilter("Item No.", BuildFilter(ItemNos));
        if ItemSDS.FindSet() then
            repeat
                AddItemSDS(TempItemSDS, ItemSDS."Item No.", ItemSDS."SDS No.");
            until ItemSDS.Next() = 0;

        foreach ItemNo in ItemNos do begin
            TempItemSDS.SetRange("Item No.", ItemNo);
            if TempItemSDS.IsEmpty() then
                AddItemSDS(TempItemSDS, ItemNo, '');
        end;
        TempItemSDS.Reset();
    end;

    procedure AddItemSDS(var TempItemSDS: Record "MSDS Item SDS" temporary; ItemNo: Code[20]; SDSNo: Code[20])
    begin
        TempItemSDS.Init();
        TempItemSDS."Item No." := ItemNo;
        TempItemSDS."SDS No." := SDSNo;
        if TempItemSDS.Insert() then;
    end;

    /// <summary>
    /// Returns the version that can be sent now for each SDS in the list, at most one for each SDS.
    /// </summary>
    procedure FindActiveVersions(var TempItemSDS: Record "MSDS Item SDS" temporary; LanguageCode: Code[10]; var TempSDSVersion: Record "MSDS SDS Version" temporary)
    var
        SDSVersion: Record "MSDS SDS Version";
        SDSNos: List of [Code[20]];
    begin
        TempSDSVersion.Reset();
        TempSDSVersion.DeleteAll();

        if TempItemSDS.FindSet() then
            repeat
                if (TempItemSDS."SDS No." <> '') and not SDSNos.Contains(TempItemSDS."SDS No.") then
                    SDSNos.Add(TempItemSDS."SDS No.");
            until TempItemSDS.Next() = 0;
        if (LanguageCode = '') or (SDSNos.Count() = 0) then
            exit;

        SDSVersion.SetRange("Language Code", LanguageCode);
        SDSVersion.SetRange(Status, SDSVersion.Status::Active);
        SDSVersion.SetFilter("SDS No.", BuildFilter(SDSNos));
        SDSVersion.SetLoadFields("Entry No.", "SDS No.", Status, "Version No.", "File Name", "Valid Until");
        if SDSVersion.FindSet() then
            repeat
                if not IsExpired(SDSVersion) then begin
                    TempSDSVersion.Init();
                    TempSDSVersion."Entry No." := SDSVersion."Entry No.";
                    TempSDSVersion."SDS No." := SDSVersion."SDS No.";
                    TempSDSVersion."Language Code" := LanguageCode;
                    TempSDSVersion.Status := SDSVersion.Status;
                    TempSDSVersion."Version No." := SDSVersion."Version No.";
                    TempSDSVersion."File Name" := SDSVersion."File Name";
                    TempSDSVersion."Valid Until" := SDSVersion."Valid Until";
                    TempSDSVersion.Insert();
                end;
            until SDSVersion.Next() = 0;
    end;

    /// <summary>
    /// Returns the languages in which the SDS of the item can be sent, or what is missing. A language counts only when every SDS
    /// of the item has a version in it, because a customer must get all of them.
    /// </summary>
    procedure GetItemSDSState(ItemNo: Code[20]; var IsReady: Boolean): Text
    var
        ItemSDS: Record "MSDS Item SDS";
        SDSVersion: Record "MSDS SDS Version";
        SDSCountByLanguage: Dictionary of [Code[10], Integer];
        MissingSDSNos: List of [Code[20]];
        SDSNos: List of [Code[20]];
        ReadyLanguages: List of [Code[20]];
        LanguageCode: Code[10];
    begin
        IsReady := false;
        ItemSDS.SetRange("Item No.", ItemNo);
        ItemSDS.SetLoadFields("SDS No.");
        if ItemSDS.FindSet() then
            repeat
                SDSNos.Add(ItemSDS."SDS No.");
                MissingSDSNos.Add(ItemSDS."SDS No.");
            until ItemSDS.Next() = 0;
        if SDSNos.Count() = 0 then
            exit(NoSDSTxt);

        SDSVersion.SetCurrentKey("SDS No.", "Language Code", Status);
        SDSVersion.SetFilter("SDS No.", BuildFilter(SDSNos));
        SDSVersion.SetRange(Status, SDSVersion.Status::Active);
        SDSVersion.SetLoadFields("SDS No.", "Language Code", "Valid Until");
        if SDSVersion.FindSet() then
            repeat
                if not IsExpired(SDSVersion) then begin
                    if MissingSDSNos.Remove(SDSVersion."SDS No.") then;
                    if not SDSCountByLanguage.ContainsKey(SDSVersion."Language Code") then
                        SDSCountByLanguage.Add(SDSVersion."Language Code", 0);
                    SDSCountByLanguage.Set(SDSVersion."Language Code", SDSCountByLanguage.Get(SDSVersion."Language Code") + 1);
                end;
            until SDSVersion.Next() = 0;
        if MissingSDSNos.Count() > 0 then
            exit(StrSubstNo(NoActiveVersionTxt, JoinCodes(MissingSDSNos)));

        foreach LanguageCode in SDSCountByLanguage.Keys() do
            if SDSCountByLanguage.Get(LanguageCode) = SDSNos.Count() then
                ReadyLanguages.Add(LanguageCode);
        if ReadyLanguages.Count() = 0 then
            exit(NoCommonLanguageTxt);
        IsReady := true;
        exit(JoinCodes(ReadyLanguages));
    end;

    local procedure JoinCodes(Codes: List of [Code[20]]) JoinedText: Text
    var
        CodeValue: Code[20];
    begin
        foreach CodeValue in Codes do begin
            if JoinedText <> '' then
                JoinedText += ', ';
            JoinedText += CodeValue;
        end;
    end;

    /// <summary>
    /// Returns the item of each SDS that covers a single item. Other SDS are left out.
    /// </summary>
    procedure GetOnlyItemNos(SDSNos: List of [Code[20]]) OnlyItemNos: Dictionary of [Code[20], Code[20]]
    var
        ItemSDS: Record "MSDS Item SDS";
        SharedSDSNos: List of [Code[20]];
        SDSNo: Code[20];
    begin
        if SDSNos.Count() = 0 then
            exit;
        ItemSDS.SetFilter("SDS No.", BuildFilter(SDSNos));
        if ItemSDS.FindSet() then
            repeat
                if OnlyItemNos.ContainsKey(ItemSDS."SDS No.") then
                    SharedSDSNos.Add(ItemSDS."SDS No.")
                else
                    OnlyItemNos.Add(ItemSDS."SDS No.", ItemSDS."Item No.");
            until ItemSDS.Next() = 0;
        foreach SDSNo in SharedSDSNos do
            if OnlyItemNos.Remove(SDSNo) then;
    end;

    /// <summary>
    /// Asks for a PDF and adds it to the SDS as a new version. The language can be empty.
    /// </summary>
    procedure AddFile(SDSNo: Code[20]; LanguageCode: Code[10])
    var
        MSDSAddFileDialog: Page "MSDS Add File Dialog";
    begin
        MSDSAddFileDialog.SetSDS(SDSNo, LanguageCode);
        RunAddFileDialog(MSDSAddFileDialog);
    end;

    /// <summary>
    /// Asks for a PDF and creates an SDS with it for the item.
    /// </summary>
    procedure AddNewSDSForItem(ItemNo: Code[20])
    var
        Item: Record Item;
        MSDSAddFileDialog: Page "MSDS Add File Dialog";
    begin
        Item.SetLoadFields(Description);
        Item.Get(ItemNo);
        MSDSAddFileDialog.SetNewSDSForItem(ItemNo, Item.Description);
        RunAddFileDialog(MSDSAddFileDialog);
    end;

    procedure RunAddFileDialog(var MSDSAddFileDialog: Page "MSDS Add File Dialog")
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        if MSDSAddFileDialog.RunModal() <> Action::OK then
            exit;
        if not MSDSAddFileDialog.IsActivationRequested() then
            exit;

        // The version stays as a draft when the user answers No or the activation fails.
        Commit();
        MSDSAddFileDialog.GetSavedVersion(SDSVersion);
        ActivateWithConfirmation(SDSVersion);
    end;

    /// <summary>
    /// Links SDS that the user selects from the list to the item.
    /// </summary>
    procedure LinkExistingSDS(ItemNo: Code[20])
    var
        ItemSDS: Record "MSDS Item SDS";
        SDS: Record "MSDS SDS";
        MSDSSDSList: Page "MSDS SDS List";
    begin
        MSDSSDSList.LookupMode(true);
        if MSDSSDSList.RunModal() <> Action::LookupOK then
            exit;
        MSDSSDSList.GetSelectedSDS(SDS);
        SDS.SetLoadFields("No.");
        if SDS.FindSet() then
            repeat
                if not ItemSDS.Get(ItemNo, SDS."No.") then
                    LinkItem(ItemNo, SDS."No.");
            until SDS.Next() = 0;
    end;

    procedure CreateSDSForItem(ItemNo: Code[20]; SDSName: Text[100]): Code[20]
    var
        SDS: Record "MSDS SDS";
    begin
        SDS.Name := SDSName;
        SDS.Insert(true);
        LinkItem(ItemNo, SDS."No.");
        exit(SDS."No.");
    end;

    local procedure LinkItem(ItemNo: Code[20]; SDSNo: Code[20])
    var
        ItemSDS: Record "MSDS Item SDS";
    begin
        ItemSDS.Validate("Item No.", ItemNo);
        ItemSDS.Validate("SDS No.", SDSNo);
        ItemSDS.Insert(true);
    end;

    /// <summary>
    /// Creates a draft with a file. SDSVersion gives the language, the dates and the version no. and returns the draft.
    /// </summary>
    procedure CreateVersion(SDSNo: Code[20]; var SDSVersion: Record "MSDS SDS Version"; FileName: Text; var InStr: InStream)
    var
        NewVersion: Record "MSDS SDS Version";
    begin
        NewVersion.Init();
        NewVersion.Validate("SDS No.", SDSNo);
        NewVersion.Validate("Version No.", SDSVersion."Version No.");
        NewVersion.Validate("Language Code", SDSVersion."Language Code");
        NewVersion.Validate("Revision Date", SDSVersion."Revision Date");
        NewVersion.Validate("Valid Until", SDSVersion."Valid Until");
        NewVersion.Insert(true);
        SaveFile(NewVersion, FileName, InStr);
        SDSVersion := NewVersion;
    end;

    /// <summary>
    /// Returns a filter for exactly these values, also when they contain filter characters.
    /// </summary>
    procedure BuildFilter(Values: List of [Code[20]]) FilterText: Text
    var
        Value: Code[20];
        ValueText: Text;
    begin
        foreach Value in Values do begin
            ValueText := Value;
            if FilterText <> '' then
                FilterText += '|';
            FilterText += '''' + ValueText.Replace('''', '''''') + '''';
        end;
    end;

    procedure SaveFile(var SDSVersion: Record "MSDS SDS Version"; FileName: Text; var InStr: InStream)
    var
        MSDSSetup: Record "MSDS Setup";
        OldSDSVersion: Record "MSDS SDS Version";
        TempBlob: Codeunit "Temp Blob";
        Storage: Interface "MSDS File Storage";
        OldStorage: Interface "MSDS File Storage";
        BlobInStr: InStream;
    begin
        SDSVersion.TestField(Status, SDSVersion.Status::Draft);
        ReadPdf(FileName, InStr, TempBlob);
        MSDSSetup.GetSetup();

        OldSDSVersion.Copy(SDSVersion);
        SDSVersion."Storage Type" := MSDSSetup."Storage Type";
        Storage := SDSVersion."Storage Type";
        TempBlob.CreateInStream(BlobInStr);
        Storage.Store(SDSVersion, FileName, BlobInStr);

        if (OldSDSVersion."Storage Type" <> SDSVersion."Storage Type") and
           (OldSDSVersion."Storage Type" <> OldSDSVersion."Storage Type"::External)
        then begin
            OldStorage := OldSDSVersion."Storage Type";
            if OldStorage.Exists(OldSDSVersion) then
                OldStorage.Remove(OldSDSVersion);
        end;
    end;

    /// <summary>
    /// Reads the file into TempBlob. Fails when it is not a PDF or is too large.
    /// </summary>
    procedure ReadPdf(FileName: Text; var InStr: InStream; var TempBlob: Codeunit "Temp Blob")
    var
        MSDSSetup: Record "MSDS Setup";
        OutStr: OutStream;
    begin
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
    end;

    procedure LoadFileToTempBlob(SDSVersion: Record "MSDS SDS Version"; var TempBlob: Codeunit "Temp Blob")
    var
        Storage: Interface "MSDS File Storage";
    begin
        if (SDSVersion."Storage Type" = SDSVersion."Storage Type"::Blob) and (not SDSVersion."File Content".HasValue()) then
            SDSVersion.CalcFields("File Content");

        Storage := SDSVersion."Storage Type";
        if not Storage.Exists(SDSVersion) then
            Error(NoFileAttachedErr);

        Storage.Retrieve(SDSVersion, TempBlob);
    end;

    procedure UploadFile(var SDSVersion: Record "MSDS SDS Version")
    var
        InStr: InStream;
        FileName: Text;
    begin
        if SelectPdf(FileName, InStr) then
            SaveFile(SDSVersion, FileName, InStr);
    end;

    procedure SelectPdf(var FileName: Text; var InStr: InStream): Boolean
    begin
        if not GuiAllowed() then
            exit(false);
        exit(UploadIntoStream(UploadTitleLbl, '', PdfFilterTok, FileName, InStr));
    end;

    procedure DownloadFile(SDSVersion: Record "MSDS SDS Version")
    var
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        FileName: Text;
    begin
        if not GuiAllowed() then
            exit;

        LoadFileToTempBlob(SDSVersion, TempBlob);
        TempBlob.CreateInStream(InStr);
        FileName := SDSVersion."File Name";
        DownloadFromStream(InStr, '', '', PdfFilterTok, FileName);
    end;

    procedure PreviewFile(SDSVersion: Record "MSDS SDS Version")
    var
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        FileName: Text;
    begin
        if not GuiAllowed() then
            exit;

        LoadFileToTempBlob(SDSVersion, TempBlob);
        TempBlob.CreateInStream(InStr);
        FileName := SDSVersion."File Name";

        if not FileName.ToLower().EndsWith('.pdf') then
            FileName += '.pdf';

        File.ViewFromStream(InStr, FileName, true);
    end;

    procedure SetLockedSDSFilter(var SDSVersion: Record "MSDS SDS Version"; SDSNo: Code[20])
    var
        CurrentFilterGroup: Integer;
    begin
        CurrentFilterGroup := SDSVersion.FilterGroup();
        SDSVersion.FilterGroup(LockedFilterGroup());
        SDSVersion.SetRange("SDS No.", SDSNo);
        SDSVersion.FilterGroup(CurrentFilterGroup);
    end;

    procedure GetLockedSDSNo(var SDSVersion: Record "MSDS SDS Version") SDSNo: Code[20]
    var
        CurrentFilterGroup: Integer;
    begin
        CurrentFilterGroup := SDSVersion.FilterGroup();
        SDSVersion.FilterGroup(LockedFilterGroup());
        if SDSVersion.GetFilter("SDS No.") <> '' then
            SDSNo := SDSVersion.GetRangeMin("SDS No.");
        SDSVersion.FilterGroup(CurrentFilterGroup);
    end;

    procedure SetLockedItemFilter(var ItemSDS: Record "MSDS Item SDS"; ItemNo: Code[20])
    var
        CurrentFilterGroup: Integer;
    begin
        CurrentFilterGroup := ItemSDS.FilterGroup();
        ItemSDS.FilterGroup(LockedFilterGroup());
        ItemSDS.SetRange("Item No.", ItemNo);
        ItemSDS.FilterGroup(CurrentFilterGroup);
    end;

    // The filter group of the page's own table view: the user cannot see or remove its filters.
    local procedure LockedFilterGroup(): Integer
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
