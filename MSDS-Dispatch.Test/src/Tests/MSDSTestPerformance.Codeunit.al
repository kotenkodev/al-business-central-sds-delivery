namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50564 "MSDS Test Performance"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure CreateInvoiceDispatchAvoidsNPlusOneOnNonMSDSItems()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        ItemNos: List of [Code[20]];
        LangCode: Code[10];
        InvNo: Code[20];
        i: Integer;
        SqlBefore: BigInteger;
        SqlDelta: BigInteger;
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'perf1@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));

        for i := 1 to 40 do begin
            MSDSTestLibrary.CreateMSDSItem(Item, false);
            ItemNos.Add(Item."No.");
        end;

        InvNo := CreatePostedInvoiceWithItems(Customer."No.", Today(), Customer."Country/Region Code", ItemNos);

        SqlBefore := SessionInformation.SqlStatementsExecuted();
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        SqlDelta := SessionInformation.SqlStatementsExecuted() - SqlBefore;

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(MSDSDispatch);
        AssertSqlBelowLimit(SqlDelta, 12);
    end;

    [Test]
    procedure CreateInvoiceDispatchAvoidsNPlusOneOnMSDSItems()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        ItemNos: List of [Code[20]];
        LangCode: Code[10];
        InvNo: Code[20];
        i: Integer;
        SqlBefore: BigInteger;
        SqlDelta: BigInteger;
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'perf2@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));

        for i := 1 to 30 do begin
            MSDSTestLibrary.CreateMSDSItem(Item, true);
            MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', MSDSDocument);
            ItemNos.Add(Item."No.");
        end;

        InvNo := CreatePostedInvoiceWithItems(Customer."No.", Today(), Customer."Country/Region Code", ItemNos);

        SqlBefore := SessionInformation.SqlStatementsExecuted();
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        SqlDelta := SessionInformation.SqlStatementsExecuted() - SqlBefore;

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchLine.SetRange("Line Status", MSDSDispatchLine."Line Status"::Ready);
        Assert.RecordCount(MSDSDispatchLine, 30);

        AssertSqlBelowLimit(SqlDelta, 50);
    end;

    [Test]
    procedure RetryDispatchAvoidsNPlusOneDocumentLookups()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        ItemNos: List of [Code[20]];
        ItemNo: Code[20];
        LangCode: Code[10];
        InvNo: Code[20];
        i: Integer;
        SqlBefore: BigInteger;
        SqlDelta: BigInteger;
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'perf3@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));

        for i := 1 to 30 do begin
            MSDSTestLibrary.CreateMSDSItem(Item, true);
            ItemNos.Add(Item."No.");
        end;

        InvNo := CreatePostedInvoiceWithItems(Customer."No.", Today(), Customer."Country/Region Code", ItemNos);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        foreach ItemNo in ItemNos do
            MSDSTestLibrary.CreateActiveDocument(ItemNo, LangCode, 'V1', MSDSDocument);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        // Activation has already retried the dispatch, so the test puts it back.
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchLine.ModifyAll("Line Status", MSDSDispatchLine."Line Status"::Missing);
        MSDSDispatch.Status := MSDSDispatch.Status::Failed;
        MSDSDispatch.Modify();

        SqlBefore := SessionInformation.SqlStatementsExecuted();
        MSDSDispatchMgt.RetryDispatch(MSDSDispatch);
        SqlDelta := SessionInformation.SqlStatementsExecuted() - SqlBefore;

        MSDSDispatch.Get(MSDSDispatch."Entry No.");
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'RetryDispatch should return dispatch to Queued.');
        AssertSqlBelowLimit(SqlDelta, 48);
    end;

    [Test]
    procedure CreateUpdateDispatchesAvoidsNPlusOneOnNonMatchingHistory()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument1: Record "MSDS Document";
        MSDSDocument2: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LangA: Code[10];
        LangB: Code[10];
        CountryB: Code[10];
        i: Integer;
        SqlBefore: BigInteger;
        SqlDelta: BigInteger;
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDS2');
        CountryB := MSDSTestLibrary.GetTestCountryCode(LangB);

        MSDSTestLibrary.CreateMSDSItem(Item, true);

        for i := 1 to 40 do begin
            MSDSTestLibrary.CreateCustomer(Customer, true, 'perf4_' + Format(i) + '@example.com', CountryB);
            MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 10, 1);
            MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);
        end;

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', MSDSDocument1);
        MSDSTestLibrary.CreateDocument(Item."No.", LangA, MSDSDocument2);
        MSDSDocument2.Validate("Version No.", 'V2');
        MSDSDocument2.Modify();

        SqlBefore := SessionInformation.SqlStatementsExecuted();
        MSDSDocumentMgt.Activate(MSDSDocument2);
        SqlDelta := SessionInformation.SqlStatementsExecuted() - SqlBefore;

        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", MSDSDocument2."Entry No.");
        Assert.RecordIsEmpty(MSDSDispatch);
        AssertSqlBelowLimit(SqlDelta, 20);
    end;

    [Test]
    procedure CreateUpdateDispatchesAvoidsNPlusOneOnMatchingCustomers()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument1: Record "MSDS Document";
        MSDSDocument2: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LangA: Code[10];
        CountryA: Code[10];
        i: Integer;
        SqlBefore: BigInteger;
        SqlDelta: BigInteger;
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        CountryA := MSDSTestLibrary.GetTestCountryCode(LangA);

        MSDSTestLibrary.CreateMSDSItem(Item, true);

        for i := 1 to 30 do begin
            MSDSTestLibrary.CreateCustomer(Customer, true, 'perf5_' + Format(i) + '@example.com', CountryA);
            MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 10, 1);
            MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);
        end;

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', MSDSDocument1);
        MSDSTestLibrary.CreateDocument(Item."No.", LangA, MSDSDocument2);
        MSDSDocument2.Validate("Version No.", 'V2');
        MSDSDocument2.Modify();

        SqlBefore := SessionInformation.SqlStatementsExecuted();
        MSDSDocumentMgt.Activate(MSDSDocument2);
        SqlDelta := SessionInformation.SqlStatementsExecuted() - SqlBefore;

        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", MSDSDocument2."Entry No.");
        Assert.RecordCount(MSDSDispatch, 30);
        AssertSqlBelowLimit(SqlDelta, 90);
    end;

    [Test]
    procedure SkipQueuedUpdatesUsesSetBasedUpdate()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument1: Record "MSDS Document";
        MSDSDocument2: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        LangA: Code[10];
        CountryA: Code[10];
        i: Integer;
        SqlBefore: BigInteger;
        SqlDelta: BigInteger;
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        CountryA := MSDSTestLibrary.GetTestCountryCode(LangA);

        MSDSTestLibrary.CreateMSDSItem(Item, true);

        for i := 1 to 30 do begin
            MSDSTestLibrary.CreateCustomer(Customer, true, 'perf6_' + Format(i) + '@example.com', CountryA);
            MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);
        end;

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', MSDSDocument1);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V2', MSDSDocument2);

        SqlBefore := SessionInformation.SqlStatementsExecuted();
        MSDSDispatchMgt.SkipQueuedUpdatesForDocument(MSDSDocument2."Entry No.");
        SqlDelta := SessionInformation.SqlStatementsExecuted() - SqlBefore;

        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", MSDSDocument2."Entry No.");
        MSDSDispatch.SetRange(Status, MSDSDispatch.Status::Skipped);
        Assert.RecordCount(MSDSDispatch, 30);
        AssertSqlBelowLimit(SqlDelta, 6);
    end;

    local procedure AssertSqlBelowLimit(SqlDelta: BigInteger; MaxExpected: BigInteger)
    var
        TooManySqlStatementsErr: Label 'Expected <= %1 SQL statements, got %2.', Comment = '%1 = maximum expected SQL statements, %2 = actual SQL statements', Locked = true;
    begin
        Assert.IsTrue(SqlDelta <= MaxExpected, StrSubstNo(TooManySqlStatementsErr, MaxExpected, SqlDelta));
    end;

    local procedure CreatePostedInvoiceWithItems(CustomerNo: Code[20]; PostingDate: Date; CountryCode: Code[10]; ItemNos: List of [Code[20]]): Code[20]
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SalesInvoiceLine: Record "Sales Invoice Line";
        ItemNo: Code[20];
        LineNo: Integer;
    begin
        SalesInvoiceHeader.Init();
        SalesInvoiceHeader."No." := CopyStr(DelChr(Format(CreateGuid()), '=', '{}-'), 1, 20);
        SalesInvoiceHeader."Sell-to Customer No." := CustomerNo;
        SalesInvoiceHeader."Posting Date" := PostingDate;
        SalesInvoiceHeader."Ship-to Country/Region Code" := CountryCode;
        SalesInvoiceHeader."Sell-to Country/Region Code" := CountryCode;
        SalesInvoiceHeader.Insert();

        foreach ItemNo in ItemNos do begin
            LineNo += 10000;
            SalesInvoiceLine.Init();
            SalesInvoiceLine."Document No." := SalesInvoiceHeader."No.";
            SalesInvoiceLine."Line No." := LineNo;
            SalesInvoiceLine."Sell-to Customer No." := CustomerNo;
            SalesInvoiceLine."Posting Date" := PostingDate;
            SalesInvoiceLine.Type := SalesInvoiceLine.Type::Item;
            SalesInvoiceLine."No." := ItemNo;
            SalesInvoiceLine.Quantity := 1;
            SalesInvoiceLine.Insert();
        end;

        exit(SalesInvoiceHeader."No.");
    end;
}
