namespace MsdsDispatch.Test.Demo;

using Microsoft.Sales.Document;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Setup;

/// <summary>
/// Creates the data of the demo scenarios. Each scenario has its own items (A, B, ...) and customers (C1, C2, ...), so they
/// can be prepared and checked in any order. Invoices are posted by BC itself, not written to the tables.
/// </summary>
codeunit 50576 "MSDS Demo Prepare"
{
    var
        MSDSDemoData: Codeunit "MSDS Demo Data";
        CurrentCode: Code[10];
        TestEmailFilterTok: Label '*@example.com', Locked = true;
        TurnedOffErr: Label 'MSDS dispatch is turned off in MSDS Setup. Turn it on before you prepare a scenario.', Comment = 'Error when a demo scenario is prepared while Enabled is off';
        UnknownScenarioErr: Label 'There is no data for scenario %1.', Comment = '%1 = scenario code';

    procedure PrepareAll()
    var
        MSDSDemoScenario: Record "MSDS Demo Scenario";
    begin
        if MSDSDemoScenario.FindSet() then
            repeat
                Prepare(MSDSDemoScenario.Code);
            until MSDSDemoScenario.Next() = 0;
    end;

    /// <summary>
    /// Puts the scenario back to its start: the documents and dispatches of an earlier run are deleted first.
    /// </summary>
    procedure Prepare(ScenarioCode: Code[10])
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then
            Error(TurnedOffErr);

        CurrentCode := ScenarioCode;
        MSDSDemoData.EnsureBaseData();
        MSDSDemoData.DeleteTransactions(MSDSDemoData.DemoFilter(ScenarioCode));

        case ScenarioCode of
            '01':
                PrepareMixedInvoice();
            '02':
                PreparePartialOrder();
            '03':
                PrepareRepeatPurchase();
            '04':
                PrepareDisabledCustomer();
            '05':
                PrepareMissingDocument();
            '06':
                PrepareOneMissingDocument();
            '07':
                PrepareCustomerWithoutEmail();
            '08':
                PrepareNoEmailNoDocument();
            '09':
                PrepareLanguages();
            '10':
                PrepareCountryWithoutLanguage();
            '11':
                PrepareDocumentList();
            '12':
                PrepareVersionHistory();
            '13':
                PrepareRevisionDates();
            '14':
                PrepareNewVersion();
            '15':
                PrepareDocumentWithoutFile();
            '16':
                PrepareTwoInvoices();
            '17':
                PrepareVersionWhileQueued();
            '18':
                PrepareExpiredWhileQueued();
            '19', '22':
                PrepareQueuedDispatch();
            '20':
                PrepareInterrupted();
            '21':
                PrepareSeveralFailed();
            '23':
                PrepareDispatchList();
            '24':
                PrepareTurnedOff();
            '25':
                PrepareRealEmail();
            '26':
                PrepareManualSend();
            '27':
                PrepareSharedSDS();
            '28':
                PrepareItemWithoutSDS();
            '29':
                PrepareReceivedVersion();
            '30':
                PrepareItemForNewSDS();
            else
                Error(UnknownScenarioErr, ScenarioCode);
        end;
    end;

    procedure DeleteAll()
    begin
        MSDSDemoData.DeleteTransactions(MSDSDemoData.AllDemoFilter());
        MSDSDemoData.DeleteItemsAndCustomers(MSDSDemoData.AllDemoFilter());
    end;

    /// <summary>
    /// Deletes the queued dispatches to the reserved domain example.com, also those that automated tests left. A queued
    /// dispatch to any other address stays.
    /// </summary>
    procedure ClearTestQueue() DeletedCount: Integer
    var
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        MSDSDispatch.SetRange(Status, MSDSDispatch.Status::Queued);
        MSDSDispatch.SetFilter("Recipient Email", TestEmailFilterTok);
        DeletedCount := MSDSDispatch.Count();
        MSDSDispatch.DeleteAll(true);
    end;

    local procedure PrepareMixedInvoice()
    var
        SalesHeader: Record "Sales Header";
    begin
        ItemWithActiveDocument('A');
        SetItem('B', false);
        SetCustomer('C1');
        CreateInvoice('INV1', 'C1', SalesHeader);
        AddLine(SalesHeader, 'A', 2, 2);
        AddLine(SalesHeader, 'B', 5, 5);
        AddLine(SalesHeader, 'A', 1, 1);
    end;

    local procedure PreparePartialOrder()
    var
        SalesHeader: Record "Sales Header";
    begin
        ItemWithActiveDocument('A');
        ItemWithActiveDocument('B');
        SetCustomer('C1');
        MSDSDemoData.CreateSalesDocument(SalesHeader."Document Type"::Order, No('SO1'), No('C1'), SalesHeader);
        AddLine(SalesHeader, 'A', 1, 1);
        AddLine(SalesHeader, 'B', 1, 0);
    end;

    local procedure PrepareRepeatPurchase()
    begin
        ItemWithActiveDocument('A');
        SetCustomer('C1');
        PostInvoice('INV1', 'C1', 'A');
        SetDispatchStatus('C1', "MSDS Dispatch Status"::Sent);
        CreateInvoiceWithItem('INV2', 'C1', 'A');
    end;

    local procedure PrepareDisabledCustomer()
    begin
        ItemWithActiveDocument('A');
        MSDSDemoData.SetCustomer(No('C1'), 'MSDS Demo: does not get SDS', MSDSDemoData.EnglishCountry(), EmailOf('C1'), false);
        CreateInvoiceWithItem('INV1', 'C1', 'A');
    end;

    local procedure PrepareMissingDocument()
    begin
        ItemWithDraftDocument('A');
        SetCustomer('C1');
        CreateInvoiceWithItem('INV1', 'C1', 'A');
    end;

    local procedure PrepareOneMissingDocument()
    var
        SalesHeader: Record "Sales Header";
    begin
        ItemWithActiveDocument('A');
        ItemWithDraftDocument('B');
        SetCustomer('C1');
        CreateInvoice('INV1', 'C1', SalesHeader);
        AddLine(SalesHeader, 'A', 1, 1);
        AddLine(SalesHeader, 'B', 1, 1);
        MSDSDemoData.PostSalesDocument(SalesHeader);
    end;

    local procedure PrepareCustomerWithoutEmail()
    begin
        ItemWithActiveDocument('A');
        SetCustomerWithEmail('C1', '');
        PostInvoice('INV1', 'C1', 'A');
    end;

    local procedure PrepareNoEmailNoDocument()
    begin
        ItemWithDraftDocument('A');
        SetCustomerWithEmail('C1', '');
        PostInvoice('INV1', 'C1', 'A');
    end;

    local procedure PrepareLanguages()
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        ItemWithActiveDocument('A');
        MSDSDemoData.CreateActiveDocument(No('A'), MSDSDemoData.German(), '1.0', Today() - 30, SDSVersion);
        SetCustomerInCountry('C1', MSDSDemoData.GermanCountry());
        SetCustomerInCountry('C2', MSDSDemoData.UkrainianCountry());
        PostInvoice('INV1', 'C1', 'A');
        PostInvoice('INV2', 'C2', 'A');
    end;

    local procedure PrepareCountryWithoutLanguage()
    begin
        ItemWithActiveDocument('A');
        SetCustomerInCountry('C1', MSDSDemoData.NoLanguageCountry());
        PostInvoice('INV1', 'C1', 'A');
    end;

    local procedure PrepareDocumentList()
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        ItemWithActiveDocument('A');

        ItemWithActiveDocument('B');
        SetValidUntil('B', Today() + 10);

        ItemWithActiveDocument('C');
        SetValidUntil('C', Today() - 1);

        ItemWithActiveDocument('D');
        SetValidUntil('D', Today() - 20);
        SDSVersion.SetRange("SDS No.", No('D'));
        SDSVersion.ModifyAll(Status, SDSVersion.Status::Expired);

        ItemWithDraftDocument('E');

        ItemWithActiveDocument('F');
        MSDSDemoData.CreateActiveDocument(No('F'), MSDSDemoData.English(), '2.0', Today() - 1, SDSVersion);
    end;

    local procedure PrepareVersionHistory()
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        ItemWithActiveDocument('A');
        MSDSDemoData.CreateActiveDocument(No('A'), MSDSDemoData.English(), '2.0', Today() - 20, SDSVersion);
        MSDSDemoData.CreateActiveDocument(No('A'), MSDSDemoData.English(), '3.0', Today() - 10, SDSVersion);
    end;

    local procedure PrepareRevisionDates()
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        SetItem('A', true);
        MSDSDemoData.CreateActiveDocument(No('A'), MSDSDemoData.English(), '2.0', Today() - 10, SDSVersion);
        CreateDraft('A', '3.0', 0D);
        CreateDraft('A', '4.0', Today() - 20);
        CreateDraft('A', '5.0', Today() - 10);
        CreateDraft('A', '6.0', Today() - 1);
    end;

    local procedure PrepareNewVersion()
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        ItemWithActiveDocument('A');
        MSDSDemoData.CreateActiveDocument(No('A'), MSDSDemoData.German(), '1.0', Today() - 30, SDSVersion);
        SetCustomer('C1');
        SetCustomer('C2');
        SetCustomerInCountry('C3', MSDSDemoData.GermanCountry());
        SetCustomer('C4');
        PostSentInvoice('INV1', 'C1', 'A');
        PostSentInvoice('INV2', 'C2', 'A');
        PostSentInvoice('INV3', 'C3', 'A');
        PostSentInvoice('INV4', 'C4', 'A');
        SetCustomerWithEmail('C4', '');
        CreateDraft('A', '2.0', Today() - 1);
    end;

    local procedure PrepareDocumentWithoutFile()
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        SetItem('A', true);
        MSDSDemoData.CreateDraftDocument(No('A'), MSDSDemoData.English(), '1.0', Today() - 1, false, SDSVersion);
    end;

    local procedure PrepareTwoInvoices()
    begin
        PrepareQueuedDispatch();
        PostInvoice('INV2', 'C1', 'A');
    end;

    local procedure PrepareVersionWhileQueued()
    begin
        PrepareQueuedDispatch();
        CreateDraft('A', '2.0', Today() - 1);
    end;

    local procedure PrepareExpiredWhileQueued()
    begin
        PrepareQueuedDispatch();
        SetValidUntil('A', Today() - 1);
    end;

    local procedure PrepareQueuedDispatch()
    begin
        ItemWithActiveDocument('A');
        SetCustomer('C1');
        PostInvoice('INV1', 'C1', 'A');
    end;

    local procedure PrepareInterrupted()
    begin
        PrepareQueuedDispatch();
        SetProcessingSince('C1', CurrentDateTime() - 2 * 60 * 60 * 1000);
        SetCustomer('C2');
        PostInvoice('INV2', 'C2', 'A');
        SetProcessingSince('C2', CurrentDateTime());
    end;

    local procedure PrepareSeveralFailed()
    begin
        ItemWithActiveDocument('A');
        SetCustomerWithEmail('C1', '');
        SetCustomerWithEmail('C2', '');
        SetCustomerWithEmail('C3', '');
        PostInvoice('INV1', 'C1', 'A');
        PostInvoice('INV2', 'C2', 'A');
        PostInvoice('INV3', 'C3', 'A');
        SetCustomer('C1');
        SetCustomer('C2');
    end;

    local procedure PrepareDispatchList()
    begin
        ItemWithActiveDocument('A');
        SetCustomer('C1');
        SetCustomer('C2');
        SetCustomer('C3');
        SetCustomer('C4');
        SetCustomerWithEmail('C5', '');
        PostInvoice('INV1', 'C1', 'A');
        PostSentInvoice('INV2', 'C2', 'A');
        PostInvoice('INV3', 'C3', 'A');
        SetDispatchStatus('C3', "MSDS Dispatch Status"::Skipped);
        PostInvoice('INV4', 'C4', 'A');
        SetProcessingSince('C4', CurrentDateTime());
        PostInvoice('INV5', 'C5', 'A');
    end;

    local procedure PrepareTurnedOff()
    begin
        PrepareQueuedDispatch();
        SetCustomer('C2');
        CreateInvoiceWithItem('INV2', 'C2', 'A');
    end;

    local procedure PrepareRealEmail()
    var
        SalesHeader: Record "Sales Header";
    begin
        ItemWithActiveDocument('A');
        ItemWithActiveDocument('B');
        SetCustomer('C1');
        CreateInvoice('INV1', 'C1', SalesHeader);
        AddLine(SalesHeader, 'A', 1, 1);
        AddLine(SalesHeader, 'B', 1, 1);
        MSDSDemoData.PostSalesDocument(SalesHeader);
    end;

    local procedure PrepareManualSend()
    begin
        ItemWithActiveDocument('A');
        ItemWithActiveDocument('B');
        SetCustomer('C1');
        PostSentInvoice('INV1', 'C1', 'A');
    end;

    local procedure PrepareSharedSDS()
    var
        SalesHeader: Record "Sales Header";
        SDSVersion: Record "MSDS SDS Version";
        ItemSuffix: Code[5];
    begin
        MSDSDemoData.CreateSDS(No('S'), 'MSDS Demo: product group');
        MSDSDemoData.CreateActiveDocument(No('S'), MSDSDemoData.English(), '1.0', Today() - 30, SDSVersion);
        SetCustomer('C1');
        CreateInvoice('INV1', 'C1', SalesHeader);
        foreach ItemSuffix in ItemSuffixes() do begin
            SetItemOnly(ItemSuffix, true);
            MSDSDemoData.LinkItem(No(ItemSuffix), No('S'));
            AddLine(SalesHeader, ItemSuffix, 1, 1);
        end;
        MSDSDemoData.PostSalesDocument(SalesHeader);
        SetDispatchStatus('C1', "MSDS Dispatch Status"::Sent);
        CreateDraft('S', '2.0', Today() - 1);
    end;

    local procedure ItemSuffixes() Suffixes: List of [Code[5]]
    begin
        Suffixes.Add('A');
        Suffixes.Add('B');
        Suffixes.Add('C');
    end;

    local procedure PrepareItemWithoutSDS()
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        SetItemOnly('A', true);
        MSDSDemoData.CreateSDS(No('S1'), 'MSDS Demo: component 1');
        MSDSDemoData.CreateActiveDocument(No('S1'), MSDSDemoData.English(), '1.0', Today() - 30, SDSVersion);
        MSDSDemoData.CreateSDS(No('S2'), 'MSDS Demo: component 2');
        MSDSDemoData.CreateActiveDocument(No('S2'), MSDSDemoData.English(), '1.0', Today() - 30, SDSVersion);
        SetCustomer('C1');
        PostInvoice('INV1', 'C1', 'A');
    end;

    local procedure PrepareReceivedVersion()
    begin
        ItemWithActiveDocument('A');
        SetCustomer('C1');
        PostSentInvoice('INV1', 'C1', 'A');
    end;

    local procedure PrepareItemForNewSDS()
    begin
        SetItemOnly('A', true);
        SetCustomer('C1');
        PostInvoice('INV1', 'C1', 'A');
    end;

    local procedure No(Suffix: Code[5]): Code[20]
    begin
        exit(MSDSDemoData.DemoNo(CurrentCode, Suffix));
    end;

    // The domain example.com is reserved, so no real person can get these emails.
    local procedure EmailOf(Suffix: Code[5]): Text[80]
    begin
        exit(LowerCase(No(Suffix)) + '@example.com');
    end;

    // A chemical gets its own SDS with the number of the item.
    local procedure SetItem(Suffix: Code[5]; MSDSRequired: Boolean)
    begin
        SetItemOnly(Suffix, MSDSRequired);
        if not MSDSRequired then
            exit;
        MSDSDemoData.CreateSDS(No(Suffix), 'MSDS Demo: chemical ' + Suffix);
        MSDSDemoData.LinkItem(No(Suffix), No(Suffix));
    end;

    local procedure SetItemOnly(Suffix: Code[5]; MSDSRequired: Boolean)
    begin
        if MSDSRequired then
            MSDSDemoData.SetItem(No(Suffix), 'MSDS Demo: chemical ' + Suffix, true)
        else
            MSDSDemoData.SetItem(No(Suffix), 'MSDS Demo: normal item ' + Suffix, false);
    end;

    local procedure ItemWithActiveDocument(Suffix: Code[5])
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        SetItem(Suffix, true);
        MSDSDemoData.CreateActiveDocument(No(Suffix), MSDSDemoData.English(), '1.0', Today() - 30, SDSVersion);
    end;

    local procedure ItemWithDraftDocument(Suffix: Code[5])
    begin
        SetItem(Suffix, true);
        CreateDraft(Suffix, '1.0', Today() - 5);
    end;

    local procedure CreateDraft(SDSSuffix: Code[5]; VersionNo: Code[20]; RevisionDate: Date)
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        MSDSDemoData.CreateDraftDocument(No(SDSSuffix), MSDSDemoData.English(), VersionNo, RevisionDate, true, SDSVersion);
    end;

    local procedure SetValidUntil(ItemSuffix: Code[5]; ValidUntil: Date)
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        SDSVersion.SetRange("SDS No.", No(ItemSuffix));
        SDSVersion.SetRange(Status, SDSVersion.Status::Active);
        SDSVersion.ModifyAll("Valid Until", ValidUntil);
    end;

    local procedure SetCustomer(Suffix: Code[5])
    begin
        SetCustomerWithEmail(Suffix, EmailOf(Suffix));
    end;

    local procedure SetCustomerWithEmail(Suffix: Code[5]; EmailText: Text[80])
    begin
        MSDSDemoData.SetCustomer(No(Suffix), 'MSDS Demo: customer ' + Suffix, MSDSDemoData.EnglishCountry(), EmailText, true);
    end;

    local procedure SetCustomerInCountry(Suffix: Code[5]; CountryCode: Code[10])
    begin
        MSDSDemoData.SetCustomer(No(Suffix), 'MSDS Demo: customer ' + Suffix, CountryCode, EmailOf(Suffix), true);
    end;

    local procedure CreateInvoice(DocSuffix: Code[5]; CustomerSuffix: Code[5]; var SalesHeader: Record "Sales Header")
    begin
        MSDSDemoData.CreateSalesDocument(SalesHeader."Document Type"::Invoice, No(DocSuffix), No(CustomerSuffix), SalesHeader);
    end;

    local procedure AddLine(SalesHeader: Record "Sales Header"; ItemSuffix: Code[5]; Qty: Decimal; QtyToInvoice: Decimal)
    begin
        MSDSDemoData.AddSalesLine(SalesHeader, No(ItemSuffix), Qty, QtyToInvoice);
    end;

    local procedure CreateInvoiceWithItem(DocSuffix: Code[5]; CustomerSuffix: Code[5]; ItemSuffix: Code[5])
    var
        SalesHeader: Record "Sales Header";
    begin
        CreateInvoice(DocSuffix, CustomerSuffix, SalesHeader);
        AddLine(SalesHeader, ItemSuffix, 1, 1);
    end;

    local procedure PostInvoice(DocSuffix: Code[5]; CustomerSuffix: Code[5]; ItemSuffix: Code[5])
    var
        SalesHeader: Record "Sales Header";
    begin
        CreateInvoice(DocSuffix, CustomerSuffix, SalesHeader);
        AddLine(SalesHeader, ItemSuffix, 1, 1);
        MSDSDemoData.PostSalesDocument(SalesHeader);
    end;

    local procedure PostSentInvoice(DocSuffix: Code[5]; CustomerSuffix: Code[5]; ItemSuffix: Code[5])
    begin
        PostInvoice(DocSuffix, CustomerSuffix, ItemSuffix);
        SetDispatchStatus(CustomerSuffix, "MSDS Dispatch Status"::Sent);
    end;

    local procedure SetDispatchStatus(CustomerSuffix: Code[5]; NewStatus: Enum "MSDS Dispatch Status")
    var
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        FindDispatch(CustomerSuffix, MSDSDispatch);
        MSDSDispatch.Status := NewStatus;
        if NewStatus = NewStatus::Sent then
            MSDSDispatch."Sent At" := CurrentDateTime();
        MSDSDispatch.Modify();
    end;

    local procedure SetProcessingSince(CustomerSuffix: Code[5]; ProcessingSince: DateTime)
    var
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        FindDispatch(CustomerSuffix, MSDSDispatch);
        MSDSDispatch.Status := MSDSDispatch.Status::Processing;
        MSDSDispatch."Processing Since" := ProcessingSince;
        MSDSDispatch.Modify();
    end;

    local procedure FindDispatch(CustomerSuffix: Code[5]; var MSDSDispatch: Record "MSDS Dispatch")
    begin
        MSDSDispatch.SetRange("Customer No.", No(CustomerSuffix));
        MSDSDispatch.FindLast();
    end;
}
