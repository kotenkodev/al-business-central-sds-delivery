namespace MsdsDispatch.Dispatch;

using Microsoft.Foundation.Address;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using MsdsDispatch.Documents;
using MsdsDispatch.Setup;

codeunit 50521 "MSDS Dispatch Mgt"
{
    InherentPermissions = X;
    InherentEntitlements = X;
    Permissions =
        tabledata "MSDS Setup" = RIM,
        tabledata "MSDS SDS Version" = R,
        tabledata "MSDS Item SDS" = R,
        tabledata "MSDS Dispatch" = RIM,
        tabledata "MSDS Dispatch Line" = RIMD;

    var
        UpdateLookbackFormulaTok: Label '<-12M>', Locked = true;
        NoRecipientEmailErr: Label 'No recipient email', Comment = 'Error text in the dispatch when the customer has no email';
        NoCountryErr: Label 'No country of delivery', Comment = 'Error text in the dispatch when neither the invoice nor the customer has a country';
        NoCountryLanguageErr: Label 'No MSDS language for country %1', Comment = '%1 = Country/Region Code';
        MissingMSDSErr: Label 'Missing MSDS: %1', Comment = '%1 = list of SDS numbers without an active version in the language of the dispatch';
        ItemsWithoutSDSErr: Label 'Items without an SDS: %1', Comment = '%1 = list of item numbers that have no Safety Data Sheet';
        TurnedOffErr: Label 'MSDS dispatch is turned off in MSDS Setup.', Comment = 'Error when a user sends documents by hand while Enabled is off in the setup';
        NoActiveDocumentsErr: Label 'There are no active MSDS documents in language %1.', Comment = '%1 = Language Code';
        NoDocumentSelectedErr: Label 'Select at least one MSDS document.', Comment = 'Error when a user sends documents by hand without a selection';
        NotActiveErr: Label 'Only active documents can be sent. Version %2 of SDS %1 is not active or its date has passed.', Comment = '%1 = SDS No., %2 = Version No.';
        SeveralLanguagesErr: Label 'All documents of one email must be in the same language. Select the documents of one language.', Comment = 'Error when a user selects documents in different languages';
        ManualSentMsg: Label 'The documents were sent to %1.', Comment = '%1 = Recipient email';
        ManualNotSentMsg: Label 'The documents were not sent. The status of dispatch %1 is %2. %3', Comment = '%1 = Dispatch entry no., %2 = Dispatch status, %3 = Error text';

    procedure CreateInvoiceDispatch(SalesInvHdrNo: Code[20])
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        MSDSSetup: Record "MSDS Setup";
        Customer: Record Customer;
        Dispatch: Record "MSDS Dispatch";
        TempItemSDS: Record "MSDS Item SDS" temporary;
        TempSDSVersion: Record "MSDS SDS Version" temporary;
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        ItemNos: List of [Code[20]];
        MissingSDSNos: List of [Code[20]];
        ItemNosWithoutSDS: List of [Code[20]];
        LineNo: Integer;
        ErrorText: Text;
        IsHandled: Boolean;
    begin
        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then
            exit;

        SalesInvoiceHeader.SetLoadFields("No.", "Sell-to Customer No.", "Ship-to Country/Region Code", "Sell-to Country/Region Code", "Order No.", "External Document No.");
        if not SalesInvoiceHeader.Get(SalesInvHdrNo) then
            exit;

        OnBeforeCreateInvoiceDispatch(SalesInvoiceHeader, IsHandled);
        if IsHandled then
            exit;

        Customer.SetLoadFields("No.", "MSDS Dispatch Enabled", "E-Mail", "Country/Region Code");
        if not Customer.Get(SalesInvoiceHeader."Sell-to Customer No.") then
            exit;
        if not Customer."MSDS Dispatch Enabled" then
            exit;

        Dispatch.SetRange("Sales Invoice No.", SalesInvHdrNo);
        if not Dispatch.IsEmpty() then
            exit;

        CollectMSDSItems(SalesInvHdrNo, ItemNos);
        if ItemNos.Count() = 0 then
            exit;

        InitInvoiceDispatchHeader(SalesInvoiceHeader, Customer, Dispatch);
        MSDSDocumentMgt.FindItemSDS(ItemNos, TempItemSDS);
        MSDSDocumentMgt.FindActiveVersions(TempItemSDS, Dispatch."Language Code", TempSDSVersion);
        RemoveReceivedSDS(Customer."No.", TempSDSVersion, TempItemSDS);
        if not TempItemSDS.FindSet() then
            exit;
        Dispatch.Insert(true);

        repeat
            LineNo += 10000;
            CreateInvoiceDispatchLine(Dispatch, TempItemSDS, LineNo, TempSDSVersion, MissingSDSNos, ItemNosWithoutSDS);
        until TempItemSDS.Next() = 0;

        ErrorText := BuildDispatchErrorText(Dispatch, MissingSDSNos, ItemNosWithoutSDS);
        if ErrorText <> '' then begin
            Dispatch.Status := Dispatch.Status::Failed;
            Dispatch."Error Text" := CopyStr(ErrorText, 1, MaxStrLen(Dispatch."Error Text"));
            Dispatch.Modify();
        end;
    end;

    /// <summary>
    /// Asks for the recipient, the language and the documents, and sends them to the customer at once.
    /// </summary>
    procedure SendToCustomer(CustomerNo: Code[20])
    var
        SDSVersion: Record "MSDS SDS Version";
        SelectedDocument: Record "MSDS SDS Version";
        MSDSSendDialog: Page "MSDS Send Dialog";
        SDSVersionList: Page "MSDS SDS Version List";
    begin
        CheckEnabled();
        MSDSSendDialog.SetCustomer(CustomerNo);
        if MSDSSendDialog.RunModal() <> Action::OK then
            exit;

        SDSVersion.SetRange("Language Code", MSDSSendDialog.GetLanguageCode());
        SDSVersion.SetRange(Status, SDSVersion.Status::Active);
        if SDSVersion.IsEmpty() then
            Error(NoActiveDocumentsErr, MSDSSendDialog.GetLanguageCode());
        SDSVersionList.SetTableView(SDSVersion);
        SDSVersionList.LookupMode(true);
        if SDSVersionList.RunModal() <> Action::LookupOK then
            exit;
        SDSVersionList.GetSelectedDocuments(SelectedDocument);

        SendManualDispatch(CreateManualDispatch(CustomerNo, MSDSSendDialog.GetRecipientEmail(), SelectedDocument));
    end;

    /// <summary>
    /// Asks for the customer and sends the selected documents at once.
    /// </summary>
    procedure SendDocuments(var SelectedDocument: Record "MSDS SDS Version")
    var
        MSDSSendDialog: Page "MSDS Send Dialog";
    begin
        CheckEnabled();
        MSDSSendDialog.SetLanguage(CheckDocumentsForSending(SelectedDocument));
        if MSDSSendDialog.RunModal() <> Action::OK then
            exit;

        SendManualDispatch(CreateManualDispatch(MSDSSendDialog.GetCustomerNo(), MSDSSendDialog.GetRecipientEmail(), SelectedDocument));
    end;

    /// <summary>
    /// Queues the selected active documents for the customer, also those that the customer already has. The settings
    /// MSDS Dispatch Enabled and MSDS Required are for automatic sending and are not checked.
    /// </summary>
    procedure CreateManualDispatch(CustomerNo: Code[20]; RecipientEmail: Text[80]; var SelectedDocument: Record "MSDS SDS Version"): Integer
    var
        Dispatch: Record "MSDS Dispatch";
        DispatchLine: Record "MSDS Dispatch Line";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        OnlyItemNos: Dictionary of [Code[20], Code[20]];
        SDSNos: List of [Code[20]];
    begin
        CheckEnabled();
        Dispatch.CheckUserCanChange();
        Dispatch.Init();
        Dispatch.Reason := Dispatch.Reason::Manual;
        Dispatch.Status := Dispatch.Status::Queued;
        Dispatch."Customer No." := CustomerNo;
        Dispatch."Recipient Email" := RecipientEmail;
        Dispatch."Language Code" := CheckDocumentsForSending(SelectedDocument);
        Dispatch.Insert(true);

        SelectedDocument.FindSet();
        repeat
            SDSNos.Add(SelectedDocument."SDS No.");
        until SelectedDocument.Next() = 0;
        OnlyItemNos := MSDSDocumentMgt.GetOnlyItemNos(SDSNos);

        SelectedDocument.FindSet();
        repeat
            DispatchLine.Init();
            DispatchLine."Dispatch Entry No." := Dispatch."Entry No.";
            DispatchLine."Line No." += 10000;
            DispatchLine."Item No." := '';
            if OnlyItemNos.ContainsKey(SelectedDocument."SDS No.") then
                DispatchLine."Item No." := OnlyItemNos.Get(SelectedDocument."SDS No.");
            SetLineDocument(DispatchLine, SelectedDocument);
            DispatchLine.Insert(true);
        until SelectedDocument.Next() = 0;
        exit(Dispatch."Entry No.");
    end;

    procedure GetCustomerLanguage(CustomerNo: Code[20]): Code[10]
    begin
        exit(GetCountryLanguage(ResolveCountry('', '', CustomerNo)));
    end;

    local procedure CheckEnabled()
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then
            Error(TurnedOffErr);
    end;

    local procedure CheckDocumentsForSending(var SelectedDocument: Record "MSDS SDS Version") LanguageCode: Code[10]
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        SelectedDocument.SetLoadFields("SDS No.", "Language Code", "Version No.", Status, "Valid Until", "File Name");
        if not SelectedDocument.FindSet() then
            Error(NoDocumentSelectedErr);
        LanguageCode := SelectedDocument."Language Code";
        repeat
            if (SelectedDocument.Status <> SelectedDocument.Status::Active) or MSDSDocumentMgt.IsExpired(SelectedDocument) then
                Error(NotActiveErr, SelectedDocument."SDS No.", SelectedDocument."Version No.");
            if SelectedDocument."Language Code" <> LanguageCode then
                Error(SeveralLanguagesErr);
        until SelectedDocument.Next() = 0;
    end;

    local procedure SendManualDispatch(EntryNo: Integer)
    var
        Dispatch: Record "MSDS Dispatch";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
    begin
        Dispatch.SetRange("Entry No.", EntryNo);
        MSDSDispatchProcessor.SendNow(Dispatch);

        Dispatch.Reset();
        Dispatch.SetLoadFields(Status, "Recipient Email", "Error Text");
        Dispatch.Get(EntryNo);
        if Dispatch.Status = Dispatch.Status::Sent then
            Message(ManualSentMsg, Dispatch."Recipient Email")
        else
            Message(ManualNotSentMsg, EntryNo, Dispatch.Status, Dispatch."Error Text");
    end;

    procedure RetryDispatches(var SelectedDispatch: Record "MSDS Dispatch"; var QueuedCount: Integer; var FailedCount: Integer)
    var
        Dispatch: Record "MSDS Dispatch";
        EntryNos: List of [Integer];
        EntryNo: Integer;
    begin
        Dispatch.CheckUserCanChange();

        // Retry changes the status, so the filtered records are collected first.
        SelectedDispatch.SetRange(Status, SelectedDispatch.Status::Failed);
        SelectedDispatch.SetLoadFields("Entry No.");
        if SelectedDispatch.FindSet() then
            repeat
                EntryNos.Add(SelectedDispatch."Entry No.");
            until SelectedDispatch.Next() = 0;

        foreach EntryNo in EntryNos do begin
            Dispatch.Get(EntryNo);
            RetryDispatch(Dispatch);
            if Dispatch.Status = Dispatch.Status::Queued then
                QueuedCount += 1
            else
                FailedCount += 1;
        end;
    end;

    /// <summary>
    /// Retries the failed invoice dispatches that wait for the SDS and language of a version that is now active.
    /// </summary>
    procedure RetryDispatchesWaitingForDocument(SDSVersion: Record "MSDS SDS Version")
    var
        Dispatch: Record "MSDS Dispatch";
        EntryNo: Integer;
    begin
        foreach EntryNo in FindDispatchesWaitingForDocument(SDSVersion) do begin
            Dispatch.Get(EntryNo);
            RetryDispatch(Dispatch);
        end;
    end;

    /// <summary>
    /// Retries the failed invoice dispatches with a missing SDS of the item, after the SDS of the item have changed.
    /// </summary>
    procedure RetryDispatchesWaitingForItem(ItemNo: Code[20])
    var
        Dispatch: Record "MSDS Dispatch";
        WaitingDispatches: Query "MSDS Waiting Dispatches";
        EntryNo: Integer;
    begin
        WaitingDispatches.SetRange(ItemNoFilter, ItemNo);
        foreach EntryNo in ReadWaitingDispatches(WaitingDispatches) do begin
            Dispatch.Get(EntryNo);
            RetryDispatch(Dispatch);
        end;
    end;

    procedure CountDispatchesWaitingForDocument(SDSVersion: Record "MSDS SDS Version"): Integer
    begin
        exit(FindDispatchesWaitingForDocument(SDSVersion).Count());
    end;

    local procedure FindDispatchesWaitingForDocument(SDSVersion: Record "MSDS SDS Version"): List of [Integer]
    var
        WaitingDispatches: Query "MSDS Waiting Dispatches";
    begin
        WaitingDispatches.SetRange(SDSNoFilter, SDSVersion."SDS No.");
        WaitingDispatches.SetRange(LanguageCodeFilter, SDSVersion."Language Code");
        exit(ReadWaitingDispatches(WaitingDispatches));
    end;

    local procedure ReadWaitingDispatches(var WaitingDispatches: Query "MSDS Waiting Dispatches") EntryNos: List of [Integer]
    begin
        WaitingDispatches.Open();
        while WaitingDispatches.Read() do
            EntryNos.Add(WaitingDispatches.EntryNo);
        WaitingDispatches.Close();
    end;

    procedure RetryDispatch(var Dispatch: Record "MSDS Dispatch")
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        DispatchLine: Record "MSDS Dispatch Line";
        OldDispatchLine: Record "MSDS Dispatch Line";
        TempSDSVersion: Record "MSDS SDS Version" temporary;
        ReceivedDocuments: Dictionary of [Integer, Boolean];
        MissingSDSNos: List of [Code[20]];
        ItemNosWithoutSDS: List of [Code[20]];
        ErrorText: Text;
    begin
        if Dispatch.Status <> Dispatch.Status::Failed then
            exit;

        RefreshRecipient(Dispatch);

        // The country or its language may have been fixed since the dispatch failed.
        if Dispatch.Reason = Dispatch.Reason::Invoice then begin
            SalesInvoiceHeader.SetLoadFields("Ship-to Country/Region Code", "Sell-to Country/Region Code", "Sell-to Customer No.");
            if SalesInvoiceHeader.Get(Dispatch."Sales Invoice No.") then
                SetInvoiceLanguage(Dispatch, SalesInvoiceHeader);
        end;

        FindVersionsOfDispatch(Dispatch, TempSDSVersion, ReceivedDocuments);

        DispatchLine.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        if DispatchLine.FindSet(true) then
            repeat
                OldDispatchLine := DispatchLine;
                if not ResolveLineDocumentFromCache(DispatchLine, TempSDSVersion) then
                    AddMissing(DispatchLine, MissingSDSNos, ItemNosWithoutSDS);
                ModifyChangedLine(OldDispatchLine, DispatchLine);
            until DispatchLine.Next() = 0;

        ErrorText := BuildDispatchErrorText(Dispatch, MissingSDSNos, ItemNosWithoutSDS);
        if ErrorText = '' then begin
            Dispatch.Status := Dispatch.Status::Queued;
            Dispatch."Next Retry At" := 0DT;
            Dispatch."Error Text" := '';
            Dispatch."Retry Count" := 0;
        end else
            Dispatch."Error Text" := CopyStr(ErrorText, 1, MaxStrLen(Dispatch."Error Text"));

        Dispatch.Modify();
    end;

    /// <summary>
    /// Resolves the lines again to the documents that are active now and leaves out those the customer already has: both
    /// can change while the dispatch waits in the queue. Returns false when there is nothing to send; the dispatch is
    /// then Skipped or Failed.
    /// </summary>
    procedure RefreshBeforeSending(var Dispatch: Record "MSDS Dispatch"): Boolean
    var
        DispatchLine: Record "MSDS Dispatch Line";
        OldDispatchLine: Record "MSDS Dispatch Line";
        TempSDSVersion: Record "MSDS SDS Version" temporary;
        ReceivedDocuments: Dictionary of [Integer, Boolean];
        MissingSDSNos: List of [Code[20]];
        ItemNosWithoutSDS: List of [Code[20]];
        HasReadyLine: Boolean;
    begin
        RefreshRecipient(Dispatch);
        FindVersionsOfDispatch(Dispatch, TempSDSVersion, ReceivedDocuments);

        // An update announces one document. When that document is no longer active, its replacement has its own update.
        if Dispatch.Reason = Dispatch.Reason::Update then begin
            TempSDSVersion.SetRange("Entry No.", Dispatch."Trigger Document Entry No.");
            if TempSDSVersion.IsEmpty() then begin
                SkipDispatch(Dispatch);
                exit(false);
            end;
            TempSDSVersion.Reset();
        end;

        DispatchLine.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        if DispatchLine.FindSet(true) then
            repeat
                OldDispatchLine := DispatchLine;
                if not ResolveLineDocumentFromCache(DispatchLine, TempSDSVersion) then
                    AddMissing(DispatchLine, MissingSDSNos, ItemNosWithoutSDS)
                else
                    if ReceivedDocuments.ContainsKey(DispatchLine."SDS Version Entry No.") then
                        DispatchLine."Line Status" := DispatchLine."Line Status"::"Already Received"
                    else
                        HasReadyLine := true;
                ModifyChangedLine(OldDispatchLine, DispatchLine);
            until DispatchLine.Next() = 0;

        if (MissingSDSNos.Count() + ItemNosWithoutSDS.Count() > 0) or (HasReadyLine and (Dispatch."Recipient Email" = '')) then begin
            Dispatch.Status := Dispatch.Status::Failed;
            Dispatch."Error Text" := CopyStr(BuildDispatchErrorText(Dispatch, MissingSDSNos, ItemNosWithoutSDS), 1, MaxStrLen(Dispatch."Error Text"));
            Dispatch."Next Retry At" := 0DT;
            Dispatch.Modify();
            exit(false);
        end;

        if not HasReadyLine then
            SkipDispatch(Dispatch);
        exit(HasReadyLine);
    end;

    /// <summary>
    /// Finds the versions that the dispatch can send now and which of them the customer already has. The lines of an
    /// invoice first follow the current SDS of their items; update and manual lines keep the SDS they were created for.
    /// </summary>
    local procedure FindVersionsOfDispatch(Dispatch: Record "MSDS Dispatch"; var TempSDSVersion: Record "MSDS SDS Version" temporary; var ReceivedDocuments: Dictionary of [Integer, Boolean])
    var
        DispatchLine: Record "MSDS Dispatch Line";
        TempItemSDS: Record "MSDS Item SDS" temporary;
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        ItemNos: List of [Code[20]];
    begin
        DispatchLine.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        DispatchLine.SetLoadFields("Item No.", "SDS No.");
        if DispatchLine.FindSet() then
            repeat
                if Dispatch.Reason <> Dispatch.Reason::Invoice then
                    MSDSDocumentMgt.AddItemSDS(TempItemSDS, DispatchLine."Item No.", DispatchLine."SDS No.")
                else
                    if not ItemNos.Contains(DispatchLine."Item No.") then
                        ItemNos.Add(DispatchLine."Item No.");
            until DispatchLine.Next() = 0;
        if Dispatch.Reason = Dispatch.Reason::Invoice then
            MSDSDocumentMgt.FindItemSDS(ItemNos, TempItemSDS);

        MSDSDocumentMgt.FindActiveVersions(TempItemSDS, Dispatch."Language Code", TempSDSVersion);
        // The user who sends by hand may repeat a document, for example when the customer has lost it.
        if Dispatch.Reason <> Dispatch.Reason::Manual then
            FindReceivedDocuments(Dispatch."Customer No.", TempSDSVersion, ReceivedDocuments);
        if Dispatch.Reason = Dispatch.Reason::Invoice then
            AlignLinesWithItemSDS(Dispatch, TempItemSDS, TempSDSVersion, ReceivedDocuments);
    end;

    local procedure AlignLinesWithItemSDS(Dispatch: Record "MSDS Dispatch"; var TempItemSDS: Record "MSDS Item SDS" temporary; var TempSDSVersion: Record "MSDS SDS Version" temporary; ReceivedDocuments: Dictionary of [Integer, Boolean])
    var
        DispatchLine: Record "MSDS Dispatch Line";
        LineNo: Integer;
    begin
        DispatchLine.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        if DispatchLine.FindSet() then
            repeat
                LineNo := DispatchLine."Line No.";
                if TempItemSDS.Get(DispatchLine."Item No.", DispatchLine."SDS No.") then
                    TempItemSDS.Delete()
                else
                    DispatchLine.Delete(true);
            until DispatchLine.Next() = 0;

        if TempItemSDS.FindSet() then
            repeat
                TempSDSVersion.SetRange("SDS No.", TempItemSDS."SDS No.");
                if not (TempSDSVersion.FindFirst() and ReceivedDocuments.ContainsKey(TempSDSVersion."Entry No.")) then begin
                    LineNo += 10000;
                    InitDispatchLine(Dispatch, TempItemSDS."Item No.", TempItemSDS."SDS No.", LineNo, DispatchLine);
                    DispatchLine.Insert(true);
                end;
            until TempItemSDS.Next() = 0;
        TempSDSVersion.Reset();
    end;

    local procedure RefreshRecipient(var Dispatch: Record "MSDS Dispatch")
    var
        Customer: Record Customer;
    begin
        // The user chose the address of a manual dispatch.
        if Dispatch.Reason = Dispatch.Reason::Manual then
            exit;
        Customer.SetLoadFields("E-Mail");
        if Customer.Get(Dispatch."Customer No.") then
            Dispatch."Recipient Email" := Customer."E-Mail";
    end;

    local procedure SkipDispatch(var Dispatch: Record "MSDS Dispatch")
    begin
        Dispatch.Status := Dispatch.Status::Skipped;
        Dispatch."Error Text" := '';
        Dispatch."Next Retry At" := 0DT;
        Dispatch.Modify();
    end;

    local procedure RemoveReceivedSDS(CustomerNo: Code[20]; var TempSDSVersion: Record "MSDS SDS Version" temporary; var TempItemSDS: Record "MSDS Item SDS" temporary)
    var
        ReceivedDocuments: Dictionary of [Integer, Boolean];
    begin
        FindReceivedDocuments(CustomerNo, TempSDSVersion, ReceivedDocuments);
        if ReceivedDocuments.Count() = 0 then
            exit;

        if TempSDSVersion.FindSet() then
            repeat
                if ReceivedDocuments.ContainsKey(TempSDSVersion."Entry No.") then begin
                    TempItemSDS.SetRange("SDS No.", TempSDSVersion."SDS No.");
                    TempItemSDS.DeleteAll();
                end;
            until TempSDSVersion.Next() = 0;
        TempItemSDS.Reset();
    end;

    local procedure FindReceivedDocuments(CustomerNo: Code[20]; var TempSDSVersion: Record "MSDS SDS Version" temporary; var ReceivedDocuments: Dictionary of [Integer, Boolean])
    var
        MSDSReceivedDocuments: Query "MSDS Received Documents";
        DocumentFilter: Text;
    begin
        if TempSDSVersion.FindSet() then
            repeat
                AppendToList(DocumentFilter, Format(TempSDSVersion."Entry No.", 0, 9), '|');
            until TempSDSVersion.Next() = 0;
        if DocumentFilter = '' then
            exit;

        MSDSReceivedDocuments.SetRange(CustomerNoFilter, CustomerNo);
        MSDSReceivedDocuments.SetFilter(DocumentEntryNo, DocumentFilter);
        MSDSReceivedDocuments.Open();
        while MSDSReceivedDocuments.Read() do
            ReceivedDocuments.Add(MSDSReceivedDocuments.DocumentEntryNo, true);
        MSDSReceivedDocuments.Close();
    end;

    procedure CreateUpdateDispatches(NewDocument: Record "MSDS SDS Version")
    var
        RecipientCountries: Dictionary of [Code[20], Code[10]];
        RecipientEmails: Dictionary of [Code[20], Text[80]];
        RecipientItems: Dictionary of [Code[20], List of [Code[20]]];
        CustNo: Code[20];
        ReplacedVersionNo: Code[20];
    begin
        FindUpdateRecipients(NewDocument, RecipientCountries, RecipientEmails, RecipientItems);
        if RecipientCountries.Count() = 0 then
            exit;

        ReplacedVersionNo := FindReplacedVersionNo(NewDocument);
        foreach CustNo in RecipientCountries.Keys() do
            CreateUpdateDispatch(CustNo, RecipientEmails.Get(CustNo), RecipientItems.Get(CustNo), NewDocument, RecipientCountries.Get(CustNo), ReplacedVersionNo);
    end;

    procedure CountUpdateRecipients(NewDocument: Record "MSDS SDS Version"): Integer
    var
        RecipientCountries: Dictionary of [Code[20], Code[10]];
        RecipientEmails: Dictionary of [Code[20], Text[80]];
        RecipientItems: Dictionary of [Code[20], List of [Code[20]]];
    begin
        FindUpdateRecipients(NewDocument, RecipientCountries, RecipientEmails, RecipientItems);
        exit(RecipientCountries.Count());
    end;

    local procedure FindUpdateRecipients(NewDocument: Record "MSDS SDS Version"; var RecipientCountries: Dictionary of [Code[20], Code[10]]; var RecipientEmails: Dictionary of [Code[20], Text[80]]; var RecipientItems: Dictionary of [Code[20], List of [Code[20]]])
    var
        CountryRegion: Record "Country/Region";
        ExistingDispatch: Record "MSDS Dispatch";
        MSDSSetup: Record "MSDS Setup";
        ItemCustomerHistory: Query "MSDS Item Customer History";
        MatchingCountries: Dictionary of [Code[10], Boolean];
        ItemNos: List of [Code[20]];
        CountryCode: Code[10];
        CustNo: Code[20];
    begin
        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then
            exit;

        CountryRegion.SetRange("MSDS Language Code", NewDocument."Language Code");
        CountryRegion.SetLoadFields(Code);
        if CountryRegion.FindSet() then
            repeat
                MatchingCountries.Add(CountryRegion.Code, true);
            until CountryRegion.Next() = 0;
        if MatchingCountries.Count() = 0 then
            exit;

        // A customer gets the new document if an invoice of the last 12 months went to a country with its language.
        ItemCustomerHistory.SetRange(SDSNoFilter, NewDocument."SDS No.");
        ItemCustomerHistory.SetFilter(PostingDateFilter, '>=%1', CalcDate(UpdateLookbackFormulaTok, Today()));
        ItemCustomerHistory.SetFilter(CustomerEmail, '<>%1', '');
        ItemCustomerHistory.Open();
        while ItemCustomerHistory.Read() do begin
            CountryCode := ItemCustomerHistory.ShipToCountryCode;
            if CountryCode = '' then
                CountryCode := ItemCustomerHistory.SellToCountryCode;
            if CountryCode = '' then
                CountryCode := ItemCustomerHistory.CustomerCountryCode;

            if MatchingCountries.ContainsKey(CountryCode) then begin
                CustNo := ItemCustomerHistory.SellToCustomerNo;
                if not RecipientCountries.ContainsKey(CustNo) then begin
                    RecipientCountries.Add(CustNo, CountryCode);
                    RecipientEmails.Add(CustNo, ItemCustomerHistory.CustomerEmail);
                    Clear(ItemNos);
                    RecipientItems.Add(CustNo, ItemNos);
                end;
                if not RecipientItems.Get(CustNo).Contains(ItemCustomerHistory.ItemNo) then
                    RecipientItems.Get(CustNo).Add(ItemCustomerHistory.ItemNo);
            end;
        end;
        ItemCustomerHistory.Close();

        if RecipientCountries.Count() = 0 then
            exit;

        ExistingDispatch.SetRange(Reason, ExistingDispatch.Reason::Update);
        ExistingDispatch.SetRange("Trigger Document Entry No.", NewDocument."Entry No.");
        ExistingDispatch.SetLoadFields("Customer No.");
        if ExistingDispatch.FindSet() then
            repeat
                if RecipientCountries.Remove(ExistingDispatch."Customer No.") then
                    RecipientEmails.Remove(ExistingDispatch."Customer No.");
            until ExistingDispatch.Next() = 0;
    end;

    // The version that the new document superseded: the latest superseded version of the SDS in the same language.
    local procedure FindReplacedVersionNo(NewDocument: Record "MSDS SDS Version"): Code[20]
    var
        ReplacedDocument: Record "MSDS SDS Version";
    begin
        ReplacedDocument.SetRange("SDS No.", NewDocument."SDS No.");
        ReplacedDocument.SetRange("Language Code", NewDocument."Language Code");
        ReplacedDocument.SetRange(Status, ReplacedDocument.Status::Superseded);
        ReplacedDocument.SetFilter("Entry No.", '<>%1', NewDocument."Entry No.");
        ReplacedDocument.SetLoadFields("Version No.");
        if ReplacedDocument.FindLast() then
            exit(ReplacedDocument."Version No.");
    end;

    procedure ShowSalesInvoice(Dispatch: Record "MSDS Dispatch")
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
    begin
        if Dispatch."Sales Invoice No." = '' then
            exit;
        SalesInvoiceHeader.Get(Dispatch."Sales Invoice No.");
        Page.Run(Page::"Posted Sales Invoice", SalesInvoiceHeader);
    end;

    procedure ShowItemDispatches(ItemNo: Code[20])
    var
        Dispatch: Record "MSDS Dispatch";
    begin
        SetItemDispatchFilter(Dispatch, ItemNo);
        Page.Run(Page::"MSDS Dispatch List", Dispatch);
    end;

    /// <summary>
    /// Filters the dispatches down to those that have a line for the item.
    /// </summary>
    procedure SetItemDispatchFilter(var Dispatch: Record "MSDS Dispatch"; ItemNo: Code[20])
    begin
        Dispatch.SetRange("Item Filter", ItemNo);
        Dispatch.SetRange("Has Item", true);
    end;

    procedure SkipQueuedUpdatesForDocument(OldDocumentEntryNo: Integer)
    var
        Dispatch: Record "MSDS Dispatch";
    begin
        Dispatch.SetRange(Reason, Dispatch.Reason::Update);
        Dispatch.SetFilter(Status, '%1|%2', Dispatch.Status::Queued, Dispatch.Status::Failed);
        Dispatch.SetRange("Trigger Document Entry No.", OldDocumentEntryNo);
        if Dispatch.IsEmpty() then
            exit;
        Dispatch.ModifyAll("Next Retry At", 0DT);
        Dispatch.ModifyAll(Status, Dispatch.Status::Skipped);
    end;

    local procedure CollectMSDSItems(SalesInvHdrNo: Code[20]; var ItemNos: List of [Code[20]])
    var
        InvoiceMSDSItems: Query "MSDS Invoice MSDS Items";
        SeenItems: Dictionary of [Code[20], Boolean];
    begin
        InvoiceMSDSItems.SetRange(DocumentNoFilter, SalesInvHdrNo);
        InvoiceMSDSItems.SetFilter(ItemNo, '<>%1', '');
        InvoiceMSDSItems.Open();
        while InvoiceMSDSItems.Read() do
            if not SeenItems.ContainsKey(InvoiceMSDSItems.ItemNo) then begin
                SeenItems.Add(InvoiceMSDSItems.ItemNo, true);
                ItemNos.Add(InvoiceMSDSItems.ItemNo);
            end;
        InvoiceMSDSItems.Close();
    end;

    local procedure InitInvoiceDispatchHeader(SalesInvoiceHeader: Record "Sales Invoice Header"; Customer: Record Customer; var Dispatch: Record "MSDS Dispatch")
    begin
        Dispatch.Reset();
        Dispatch.Init();
        Dispatch.Reason := Dispatch.Reason::Invoice;
        Dispatch.Status := Dispatch.Status::Queued;
        Dispatch."Sales Invoice No." := SalesInvoiceHeader."No.";
        Dispatch."Order No." := SalesInvoiceHeader."Order No.";
        Dispatch."External Document No." := SalesInvoiceHeader."External Document No.";
        Dispatch."Customer No." := Customer."No.";
        Dispatch."Recipient Email" := Customer."E-Mail";
        SetInvoiceLanguage(Dispatch, SalesInvoiceHeader);
    end;

    local procedure SetInvoiceLanguage(var Dispatch: Record "MSDS Dispatch"; SalesInvoiceHeader: Record "Sales Invoice Header")
    begin
        Dispatch."Country/Region Code" := GetInvoiceCountry(SalesInvoiceHeader);
        Dispatch."Language Code" := GetCountryLanguage(Dispatch."Country/Region Code");
    end;

    local procedure GetInvoiceCountry(SalesInvoiceHeader: Record "Sales Invoice Header"): Code[10]
    begin
        exit(ResolveCountry(SalesInvoiceHeader."Ship-to Country/Region Code", SalesInvoiceHeader."Sell-to Country/Region Code", SalesInvoiceHeader."Sell-to Customer No."));
    end;

    local procedure ResolveCountry(ShipToCountryCode: Code[10]; SellToCountryCode: Code[10]; CustomerNo: Code[20]): Code[10]
    var
        Customer: Record Customer;
    begin
        // REACH: the MSDS must be in the language of the country where the product is placed on the market.
        if ShipToCountryCode <> '' then
            exit(ShipToCountryCode);
        if SellToCountryCode <> '' then
            exit(SellToCountryCode);
        Customer.SetLoadFields("Country/Region Code");
        if Customer.Get(CustomerNo) then
            exit(Customer."Country/Region Code");
        exit('');
    end;

    local procedure GetCountryLanguage(CountryCode: Code[10]): Code[10]
    var
        CountryRegion: Record "Country/Region";
    begin
        if CountryCode = '' then
            exit('');
        CountryRegion.SetLoadFields("MSDS Language Code");
        if CountryRegion.Get(CountryCode) then
            exit(CountryRegion."MSDS Language Code");
        exit('');
    end;

    local procedure CreateInvoiceDispatchLine(Dispatch: Record "MSDS Dispatch"; ItemSDS: Record "MSDS Item SDS"; LineNo: Integer; var TempSDSVersion: Record "MSDS SDS Version" temporary; MissingSDSNos: List of [Code[20]]; ItemNosWithoutSDS: List of [Code[20]])
    var
        DispatchLine: Record "MSDS Dispatch Line";
    begin
        InitDispatchLine(Dispatch, ItemSDS."Item No.", ItemSDS."SDS No.", LineNo, DispatchLine);
        if not ResolveLineDocumentFromCache(DispatchLine, TempSDSVersion) then
            AddMissing(DispatchLine, MissingSDSNos, ItemNosWithoutSDS);
        DispatchLine.Insert(true);
    end;

    local procedure InitDispatchLine(Dispatch: Record "MSDS Dispatch"; ItemNo: Code[20]; SDSNo: Code[20]; LineNo: Integer; var DispatchLine: Record "MSDS Dispatch Line")
    begin
        DispatchLine.Init();
        DispatchLine."Dispatch Entry No." := Dispatch."Entry No.";
        DispatchLine."Line No." := LineNo;
        DispatchLine."Item No." := ItemNo;
        DispatchLine."SDS No." := SDSNo;
    end;

    local procedure AddMissing(DispatchLine: Record "MSDS Dispatch Line"; MissingSDSNos: List of [Code[20]]; ItemNosWithoutSDS: List of [Code[20]])
    begin
        if DispatchLine."SDS No." = '' then begin
            if not ItemNosWithoutSDS.Contains(DispatchLine."Item No.") then
                ItemNosWithoutSDS.Add(DispatchLine."Item No.");
        end else
            if not MissingSDSNos.Contains(DispatchLine."SDS No.") then
                MissingSDSNos.Add(DispatchLine."SDS No.");
    end;

    local procedure ResolveLineDocumentFromCache(var DispatchLine: Record "MSDS Dispatch Line"; var TempSDSVersion: Record "MSDS SDS Version" temporary): Boolean
    begin
        TempSDSVersion.Reset();
        TempSDSVersion.SetRange("SDS No.", DispatchLine."SDS No.");
        if not TempSDSVersion.FindFirst() then begin
            DispatchLine."SDS Version Entry No." := 0;
            DispatchLine."Version No." := '';
            DispatchLine."File Name" := '';
            DispatchLine."Line Status" := DispatchLine."Line Status"::Missing;
            exit(false);
        end;

        SetLineDocument(DispatchLine, TempSDSVersion);
        exit(true);
    end;

    // Most lines are still the same when the dispatch is sent, so they need no write.
    local procedure ModifyChangedLine(OldDispatchLine: Record "MSDS Dispatch Line"; var DispatchLine: Record "MSDS Dispatch Line")
    begin
        if (DispatchLine."SDS Version Entry No." <> OldDispatchLine."SDS Version Entry No.") or
           (DispatchLine."Version No." <> OldDispatchLine."Version No.") or
           (DispatchLine."File Name" <> OldDispatchLine."File Name") or
           (DispatchLine."Line Status" <> OldDispatchLine."Line Status")
        then
            DispatchLine.Modify();
    end;

    local procedure SetLineDocument(var DispatchLine: Record "MSDS Dispatch Line"; SDSVersion: Record "MSDS SDS Version")
    begin
        DispatchLine."SDS No." := SDSVersion."SDS No.";
        DispatchLine."SDS Version Entry No." := SDSVersion."Entry No.";
        DispatchLine."Version No." := SDSVersion."Version No.";
        DispatchLine."File Name" := SDSVersion."File Name";
        DispatchLine."Line Status" := DispatchLine."Line Status"::Ready;
    end;

    local procedure CreateUpdateDispatch(CustomerNo: Code[20]; RecipientEmail: Text[80]; ItemNos: List of [Code[20]]; NewDocument: Record "MSDS SDS Version"; CountryCode: Code[10]; ReplacedVersionNo: Code[20])
    var
        Dispatch: Record "MSDS Dispatch";
        DispatchLine: Record "MSDS Dispatch Line";
        ItemNo: Code[20];
        LineNo: Integer;
    begin
        Dispatch.Init();
        Dispatch.Reason := Dispatch.Reason::Update;
        Dispatch.Status := Dispatch.Status::Queued;
        Dispatch."Trigger Document Entry No." := NewDocument."Entry No.";
        Dispatch."Customer No." := CustomerNo;
        Dispatch."Recipient Email" := RecipientEmail;
        Dispatch."Country/Region Code" := CountryCode;
        Dispatch."Language Code" := NewDocument."Language Code";
        Dispatch.Insert(true);

        foreach ItemNo in ItemNos do begin
            LineNo += 10000;
            InitDispatchLine(Dispatch, ItemNo, NewDocument."SDS No.", LineNo, DispatchLine);
            SetLineDocument(DispatchLine, NewDocument);
            DispatchLine."Replaced Version No." := ReplacedVersionNo;
            DispatchLine.Insert(true);
        end;
    end;

    local procedure BuildDispatchErrorText(Dispatch: Record "MSDS Dispatch"; MissingSDSNos: List of [Code[20]]; ItemNosWithoutSDS: List of [Code[20]]) ErrorText: Text
    begin
        if Dispatch."Recipient Email" = '' then
            ErrorText := NoRecipientEmailErr;

        // Without a language every SDS is missing, so the language error replaces the lists.
        if Dispatch."Language Code" = '' then begin
            if Dispatch."Country/Region Code" = '' then
                AppendToList(ErrorText, NoCountryErr, '; ')
            else
                AppendToList(ErrorText, StrSubstNo(NoCountryLanguageErr, Dispatch."Country/Region Code"), '; ');
        end else begin
            if MissingSDSNos.Count() > 0 then
                AppendToList(ErrorText, StrSubstNo(MissingMSDSErr, JoinNos(MissingSDSNos)), '; ');
            if ItemNosWithoutSDS.Count() > 0 then
                AppendToList(ErrorText, StrSubstNo(ItemsWithoutSDSErr, JoinNos(ItemNosWithoutSDS)), '; ');
        end;
    end;

    local procedure JoinNos(Nos: List of [Code[20]]) Joined: Text
    var
        No: Code[20];
    begin
        foreach No in Nos do
            AppendToList(Joined, No, ', ');
    end;

    local procedure AppendToList(var List: Text; Value: Text; Separator: Text)
    begin
        if List <> '' then
            List += Separator;
        List += Value;
    end;

    [IntegrationEvent(false, false)]
    local procedure OnBeforeCreateInvoiceDispatch(SalesInvoiceHeader: Record "Sales Invoice Header"; var IsHandled: Boolean)
    begin
    end;
}
