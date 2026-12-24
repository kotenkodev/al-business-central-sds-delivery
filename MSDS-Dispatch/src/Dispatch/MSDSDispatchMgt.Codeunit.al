namespace MsdsDispatch.Dispatch;

using Microsoft.Foundation.Address;
using Microsoft.Inventory.Item;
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
        tabledata "MSDS Document" = R,
        tabledata "MSDS Dispatch" = RIM,
        tabledata "MSDS Dispatch Line" = RIM;

    var
        UpdateLookbackFormulaTok: Label '<-12M>', Locked = true;
        NoRecipientEmailErr: Label 'No recipient email', Comment = 'Error text in the dispatch when the customer has no email';
        NoCountryErr: Label 'No country of delivery', Comment = 'Error text in the dispatch when neither the invoice nor the customer has a country';
        NoCountryLanguageErr: Label 'No MSDS language for country %1', Comment = '%1 = Country/Region Code';
        MissingMSDSErr: Label 'Missing MSDS: %1', Comment = '%1 = list of item numbers without an active MSDS';
        TurnedOffErr: Label 'MSDS dispatch is turned off in MSDS Setup.', Comment = 'Error when a user sends documents by hand while Enabled is off in the setup';
        NoActiveDocumentsErr: Label 'There are no active MSDS documents in language %1.', Comment = '%1 = Language Code';
        NoDocumentSelectedErr: Label 'Select at least one MSDS document.', Comment = 'Error when a user sends documents by hand without a selection';
        NotActiveErr: Label 'Only active documents can be sent. The document of item %1, version %2, is not active or its date has passed.', Comment = '%1 = Item No., %2 = Version No.';
        SeveralLanguagesErr: Label 'All documents of one email must be in the same language. Select the documents of one language.', Comment = 'Error when a user selects documents in different languages';
        ManualSentMsg: Label 'The documents were sent to %1.', Comment = '%1 = Recipient email';
        ManualNotSentMsg: Label 'The documents were not sent. The status of dispatch %1 is %2. %3', Comment = '%1 = Dispatch entry no., %2 = Dispatch status, %3 = Error text';

    procedure CreateInvoiceDispatch(SalesInvHdrNo: Code[20])
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        MSDSSetup: Record "MSDS Setup";
        Customer: Record Customer;
        Dispatch: Record "MSDS Dispatch";
        TempMSDSDocument: Record "MSDS Document" temporary;
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        ItemNos: List of [Code[20]];
        ItemNo: Code[20];
        LineNo: Integer;
        MissingItems: Text;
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
        MSDSDocumentMgt.FindActiveDocuments(ItemNos, Dispatch."Language Code", TempMSDSDocument);
        RemoveReceivedItems(Customer."No.", TempMSDSDocument, ItemNos);
        if ItemNos.Count() = 0 then
            exit;
        Dispatch.Insert(true);

        foreach ItemNo in ItemNos do begin
            LineNo += 10000;
            if not CreateInvoiceDispatchLine(Dispatch, ItemNo, LineNo, TempMSDSDocument) then
                AppendToList(MissingItems, ItemNo);
        end;

        ErrorText := BuildDispatchErrorText(Dispatch, MissingItems);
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
        MSDSDocument: Record "MSDS Document";
        SelectedDocument: Record "MSDS Document";
        MSDSSendDialog: Page "MSDS Send Dialog";
        MSDSDocumentList: Page "MSDS Document List";
    begin
        CheckEnabled();
        MSDSSendDialog.SetCustomer(CustomerNo);
        if MSDSSendDialog.RunModal() <> Action::OK then
            exit;

        MSDSDocument.SetRange("Language Code", MSDSSendDialog.GetLanguageCode());
        MSDSDocument.SetRange(Status, MSDSDocument.Status::Active);
        if MSDSDocument.IsEmpty() then
            Error(NoActiveDocumentsErr, MSDSSendDialog.GetLanguageCode());
        MSDSDocumentList.SetTableView(MSDSDocument);
        MSDSDocumentList.LookupMode(true);
        if MSDSDocumentList.RunModal() <> Action::LookupOK then
            exit;
        MSDSDocumentList.GetSelectedDocuments(SelectedDocument);

        SendManualDispatch(CreateManualDispatch(CustomerNo, MSDSSendDialog.GetRecipientEmail(), SelectedDocument));
    end;

    /// <summary>
    /// Asks for the customer and sends the selected documents at once.
    /// </summary>
    procedure SendDocuments(var SelectedDocument: Record "MSDS Document")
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
    procedure CreateManualDispatch(CustomerNo: Code[20]; RecipientEmail: Text[80]; var SelectedDocument: Record "MSDS Document"): Integer
    var
        Dispatch: Record "MSDS Dispatch";
        DispatchLine: Record "MSDS Dispatch Line";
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
            DispatchLine.Init();
            DispatchLine."Dispatch Entry No." := Dispatch."Entry No.";
            DispatchLine."Line No." += 10000;
            DispatchLine."Item No." := SelectedDocument."Item No.";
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

    local procedure CheckDocumentsForSending(var SelectedDocument: Record "MSDS Document") LanguageCode: Code[10]
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        SelectedDocument.SetLoadFields("Item No.", "Language Code", "Version No.", Status, "Valid Until", "File Name");
        if not SelectedDocument.FindSet() then
            Error(NoDocumentSelectedErr);
        LanguageCode := SelectedDocument."Language Code";
        repeat
            if (SelectedDocument.Status <> SelectedDocument.Status::Active) or MSDSDocumentMgt.IsExpired(SelectedDocument) then
                Error(NotActiveErr, SelectedDocument."Item No.", SelectedDocument."Version No.");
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
    /// Retries the failed invoice dispatches that wait for the item and language of a document that is now active.
    /// </summary>
    procedure RetryDispatchesWaitingForDocument(MSDSDocument: Record "MSDS Document")
    var
        Dispatch: Record "MSDS Dispatch";
        EntryNo: Integer;
    begin
        foreach EntryNo in FindDispatchesWaitingForDocument(MSDSDocument) do begin
            Dispatch.Get(EntryNo);
            RetryDispatch(Dispatch);
        end;
    end;

    procedure CountDispatchesWaitingForDocument(MSDSDocument: Record "MSDS Document"): Integer
    begin
        exit(FindDispatchesWaitingForDocument(MSDSDocument).Count());
    end;

    local procedure FindDispatchesWaitingForDocument(MSDSDocument: Record "MSDS Document") EntryNos: List of [Integer]
    var
        Dispatch: Record "MSDS Dispatch";
        DispatchLine: Record "MSDS Dispatch Line";
    begin
        DispatchLine.SetRange("Item No.", MSDSDocument."Item No.");
        DispatchLine.SetRange("Line Status", DispatchLine."Line Status"::Missing);
        DispatchLine.SetLoadFields("Dispatch Entry No.");
        Dispatch.SetLoadFields(Status, Reason, "Language Code");
        if DispatchLine.FindSet() then
            repeat
                if Dispatch.Get(DispatchLine."Dispatch Entry No.") then
                    if (Dispatch.Status = Dispatch.Status::Failed) and
                       (Dispatch.Reason = Dispatch.Reason::Invoice) and
                       (Dispatch."Language Code" = MSDSDocument."Language Code") and
                       (not EntryNos.Contains(Dispatch."Entry No."))
                    then
                        EntryNos.Add(Dispatch."Entry No.");
            until DispatchLine.Next() = 0;
    end;

    procedure RetryDispatch(var Dispatch: Record "MSDS Dispatch")
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        DispatchLine: Record "MSDS Dispatch Line";
        TempMSDSDocument: Record "MSDS Document" temporary;
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        ItemNos: List of [Code[20]];
        SeenItems: Dictionary of [Code[20], Boolean];
        MissingItems: Text;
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

        DispatchLine.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        DispatchLine.SetLoadFields("Item No.");
        if DispatchLine.FindSet() then
            repeat
                if not SeenItems.ContainsKey(DispatchLine."Item No.") then begin
                    SeenItems.Add(DispatchLine."Item No.", true);
                    ItemNos.Add(DispatchLine."Item No.");
                end;
            until DispatchLine.Next() = 0;

        MSDSDocumentMgt.FindActiveDocuments(ItemNos, Dispatch."Language Code", TempMSDSDocument);

        DispatchLine.SetLoadFields();
        if DispatchLine.FindSet(true) then
            repeat
                if not ResolveLineDocumentFromCache(DispatchLine, TempMSDSDocument) then
                    AppendToList(MissingItems, DispatchLine."Item No.");
                DispatchLine.Modify();
            until DispatchLine.Next() = 0;

        ErrorText := BuildDispatchErrorText(Dispatch, MissingItems);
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
        TempMSDSDocument: Record "MSDS Document" temporary;
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        ReceivedDocuments: Dictionary of [Integer, Boolean];
        ItemNos: List of [Code[20]];
        MissingItems: Text;
        HasReadyLine: Boolean;
    begin
        DispatchLine.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        DispatchLine.SetLoadFields("Item No.");
        if DispatchLine.FindSet() then
            repeat
                if not ItemNos.Contains(DispatchLine."Item No.") then
                    ItemNos.Add(DispatchLine."Item No.");
            until DispatchLine.Next() = 0;

        RefreshRecipient(Dispatch);
        MSDSDocumentMgt.FindActiveDocuments(ItemNos, Dispatch."Language Code", TempMSDSDocument);

        // An update announces one document. When that document is no longer active, its replacement has its own update.
        if Dispatch.Reason = Dispatch.Reason::Update then begin
            TempMSDSDocument.SetRange("Entry No.", Dispatch."Trigger Document Entry No.");
            if TempMSDSDocument.IsEmpty() then begin
                SkipDispatch(Dispatch);
                exit(false);
            end;
            TempMSDSDocument.Reset();
        end;

        // The user who sends by hand may repeat a document, for example when the customer has lost it.
        if Dispatch.Reason <> Dispatch.Reason::Manual then
            FindReceivedDocuments(Dispatch."Customer No.", TempMSDSDocument, ReceivedDocuments);

        DispatchLine.SetLoadFields();
        if DispatchLine.FindSet(true) then
            repeat
                if not ResolveLineDocumentFromCache(DispatchLine, TempMSDSDocument) then
                    AppendToList(MissingItems, DispatchLine."Item No.")
                else
                    if ReceivedDocuments.ContainsKey(DispatchLine."MSDS Document Entry No.") then
                        DispatchLine."Line Status" := DispatchLine."Line Status"::"Already Received"
                    else
                        HasReadyLine := true;
                DispatchLine.Modify();
            until DispatchLine.Next() = 0;

        if (MissingItems <> '') or (HasReadyLine and (Dispatch."Recipient Email" = '')) then begin
            Dispatch.Status := Dispatch.Status::Failed;
            Dispatch."Error Text" := CopyStr(BuildDispatchErrorText(Dispatch, MissingItems), 1, MaxStrLen(Dispatch."Error Text"));
            Dispatch."Next Retry At" := 0DT;
            Dispatch.Modify();
            exit(false);
        end;

        if not HasReadyLine then
            SkipDispatch(Dispatch);
        exit(HasReadyLine);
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

    local procedure RemoveReceivedItems(CustomerNo: Code[20]; var TempMSDSDocument: Record "MSDS Document" temporary; var ItemNos: List of [Code[20]])
    var
        ReceivedDocuments: Dictionary of [Integer, Boolean];
    begin
        FindReceivedDocuments(CustomerNo, TempMSDSDocument, ReceivedDocuments);
        if ReceivedDocuments.Count() = 0 then
            exit;

        if TempMSDSDocument.FindSet() then
            repeat
                if ReceivedDocuments.ContainsKey(TempMSDSDocument."Entry No.") then
                    ItemNos.Remove(TempMSDSDocument."Item No.");
            until TempMSDSDocument.Next() = 0;
    end;

    local procedure FindReceivedDocuments(CustomerNo: Code[20]; var TempMSDSDocument: Record "MSDS Document" temporary; var ReceivedDocuments: Dictionary of [Integer, Boolean])
    var
        MSDSReceivedDocuments: Query "MSDS Received Documents";
        DocumentFilter: Text;
    begin
        if TempMSDSDocument.FindSet() then
            repeat
                AppendToList(DocumentFilter, Format(TempMSDSDocument."Entry No.", 0, 9), '|');
            until TempMSDSDocument.Next() = 0;
        if DocumentFilter = '' then
            exit;

        MSDSReceivedDocuments.SetRange(CustomerNoFilter, CustomerNo);
        MSDSReceivedDocuments.SetFilter(DocumentEntryNo, DocumentFilter);
        MSDSReceivedDocuments.Open();
        while MSDSReceivedDocuments.Read() do
            ReceivedDocuments.Add(MSDSReceivedDocuments.DocumentEntryNo, true);
        MSDSReceivedDocuments.Close();
    end;

    procedure CreateUpdateDispatches(NewDocument: Record "MSDS Document")
    var
        RecipientCountries: Dictionary of [Code[20], Code[10]];
        RecipientEmails: Dictionary of [Code[20], Text[80]];
        CustNo: Code[20];
        ReplacedVersionNo: Code[20];
    begin
        FindUpdateRecipients(NewDocument, RecipientCountries, RecipientEmails);
        if RecipientCountries.Count() = 0 then
            exit;

        ReplacedVersionNo := FindReplacedVersionNo(NewDocument);
        foreach CustNo in RecipientCountries.Keys() do
            CreateUpdateDispatch(CustNo, RecipientEmails.Get(CustNo), NewDocument, RecipientCountries.Get(CustNo), ReplacedVersionNo);
    end;

    procedure CountUpdateRecipients(NewDocument: Record "MSDS Document"): Integer
    var
        RecipientCountries: Dictionary of [Code[20], Code[10]];
        RecipientEmails: Dictionary of [Code[20], Text[80]];
    begin
        FindUpdateRecipients(NewDocument, RecipientCountries, RecipientEmails);
        exit(RecipientCountries.Count());
    end;

    local procedure FindUpdateRecipients(NewDocument: Record "MSDS Document"; var RecipientCountries: Dictionary of [Code[20], Code[10]]; var RecipientEmails: Dictionary of [Code[20], Text[80]])
    var
        Item: Record Item;
        CountryRegion: Record "Country/Region";
        ExistingDispatch: Record "MSDS Dispatch";
        MSDSSetup: Record "MSDS Setup";
        ItemCustomerHistory: Query "MSDS Item Customer History";
        MatchingCountries: Dictionary of [Code[10], Boolean];
        CountryCode: Code[10];
    begin
        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then
            exit;

        Item.SetLoadFields("MSDS Required");
        if not Item.Get(NewDocument."Item No.") then
            exit;
        if not Item."MSDS Required" then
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
        ItemCustomerHistory.SetRange(ItemNoFilter, NewDocument."Item No.");
        ItemCustomerHistory.SetFilter(PostingDateFilter, '>=%1', CalcDate(UpdateLookbackFormulaTok, Today()));
        ItemCustomerHistory.SetFilter(CustomerEmail, '<>%1', '');
        ItemCustomerHistory.Open();
        while ItemCustomerHistory.Read() do
            if not RecipientCountries.ContainsKey(ItemCustomerHistory.SellToCustomerNo) then begin
                CountryCode := ItemCustomerHistory.ShipToCountryCode;
                if CountryCode = '' then
                    CountryCode := ItemCustomerHistory.SellToCountryCode;
                if CountryCode = '' then
                    CountryCode := ItemCustomerHistory.CustomerCountryCode;

                if MatchingCountries.ContainsKey(CountryCode) then begin
                    RecipientCountries.Add(ItemCustomerHistory.SellToCustomerNo, CountryCode);
                    RecipientEmails.Add(ItemCustomerHistory.SellToCustomerNo, ItemCustomerHistory.CustomerEmail);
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

    // The version that the new document superseded: the latest superseded document of the item in the same language.
    local procedure FindReplacedVersionNo(NewDocument: Record "MSDS Document"): Code[20]
    var
        ReplacedDocument: Record "MSDS Document";
    begin
        ReplacedDocument.SetRange("Item No.", NewDocument."Item No.");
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

    local procedure CreateInvoiceDispatchLine(Dispatch: Record "MSDS Dispatch"; ItemNo: Code[20]; LineNo: Integer; var TempMSDSDocument: Record "MSDS Document" temporary) Found: Boolean
    var
        DispatchLine: Record "MSDS Dispatch Line";
    begin
        DispatchLine.Init();
        DispatchLine."Dispatch Entry No." := Dispatch."Entry No.";
        DispatchLine."Line No." := LineNo;
        DispatchLine."Item No." := ItemNo;
        Found := ResolveLineDocumentFromCache(DispatchLine, TempMSDSDocument);
        DispatchLine.Insert(true);
    end;

    local procedure ResolveLineDocumentFromCache(var DispatchLine: Record "MSDS Dispatch Line"; var TempMSDSDocument: Record "MSDS Document" temporary): Boolean
    begin
        TempMSDSDocument.Reset();
        TempMSDSDocument.SetRange("Item No.", DispatchLine."Item No.");
        if not TempMSDSDocument.FindFirst() then begin
            DispatchLine."MSDS Document Entry No." := 0;
            DispatchLine."Version No." := '';
            DispatchLine."File Name" := '';
            DispatchLine."Line Status" := DispatchLine."Line Status"::Missing;
            exit(false);
        end;

        SetLineDocument(DispatchLine, TempMSDSDocument);
        exit(true);
    end;

    local procedure SetLineDocument(var DispatchLine: Record "MSDS Dispatch Line"; MSDSDocument: Record "MSDS Document")
    begin
        DispatchLine."MSDS Document Entry No." := MSDSDocument."Entry No.";
        DispatchLine."Version No." := MSDSDocument."Version No.";
        DispatchLine."File Name" := MSDSDocument."File Name";
        DispatchLine."Line Status" := DispatchLine."Line Status"::Ready;
    end;

    local procedure CreateUpdateDispatch(CustomerNo: Code[20]; RecipientEmail: Text[80]; NewDocument: Record "MSDS Document"; CountryCode: Code[10]; ReplacedVersionNo: Code[20])
    var
        Dispatch: Record "MSDS Dispatch";
        DispatchLine: Record "MSDS Dispatch Line";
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

        DispatchLine.Init();
        DispatchLine."Dispatch Entry No." := Dispatch."Entry No.";
        DispatchLine."Line No." := 10000;
        DispatchLine."Item No." := NewDocument."Item No.";
        SetLineDocument(DispatchLine, NewDocument);
        DispatchLine."Replaced Version No." := ReplacedVersionNo;
        DispatchLine.Insert(true);
    end;

    local procedure BuildDispatchErrorText(Dispatch: Record "MSDS Dispatch"; MissingItems: Text) ErrorText: Text
    begin
        if Dispatch."Recipient Email" = '' then
            ErrorText := NoRecipientEmailErr;

        // Without a language every item is missing, so the language error replaces the item list.
        if Dispatch."Language Code" = '' then begin
            if Dispatch."Country/Region Code" = '' then
                AppendToList(ErrorText, NoCountryErr, '; ')
            else
                AppendToList(ErrorText, StrSubstNo(NoCountryLanguageErr, Dispatch."Country/Region Code"), '; ');
        end else
            if MissingItems <> '' then
                AppendToList(ErrorText, StrSubstNo(MissingMSDSErr, MissingItems), '; ');
    end;

    local procedure AppendToList(var List: Text; Value: Text)
    begin
        AppendToList(List, Value, ', ');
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
