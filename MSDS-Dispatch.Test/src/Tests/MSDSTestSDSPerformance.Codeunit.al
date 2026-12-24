namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Senders;
using System.TestLibraries.Utilities;

/// <summary>
/// Runs each step with few and with many records. The number of SQL statements may grow only by the writes: a step
/// that also reads once for each record fails.
/// </summary>
codeunit 50583 "MSDS Test SDS Performance"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSTestLibrary: Codeunit "MSDS Test Library";
        SqlBefore: BigInteger;
        GrowthErr: Label '%1: %2 SQL for %3 records, %4 SQL for %5 records. Allowed for each extra record: %6.', Locked = true;

    [Test]
    procedure InvoiceWithOwnSDS()
    begin
        AssertGrowth('Invoice, own SDS', MeasureInvoice(Few(), false), MeasureInvoice(Many(), false), 0);
    end;

    [Test]
    procedure InvoiceWithSharedSDS()
    begin
        AssertGrowth('Invoice, shared SDS', MeasureInvoice(Few(), true), MeasureInvoice(Many(), true), 0);
    end;

    [Test]
    procedure RetryOfOneDispatch()
    begin
        AssertGrowth('Retry', MeasureRetry(Few()), MeasureRetry(Many()), 0);
    end;

    [Test]
    procedure RefreshOfOneDispatch()
    begin
        AssertGrowth('Refresh before sending', MeasureRefresh(Few()), MeasureRefresh(Many()), 0);
    end;

    [Test]
    procedure EmailOfOneDispatch()
    begin
        AssertGrowth('Email text', MeasureEmail(Few()), MeasureEmail(Many()), 0);
    end;

    [Test]
    procedure ManualDispatch()
    begin
        AssertGrowth('Manual dispatch', MeasureManual(Few()), MeasureManual(Many()), 0);
    end;

    [Test]
    procedure NewVersionForManyCustomers()
    begin
        AssertGrowth('New version, customers', MeasureNewVersion(Few()), MeasureNewVersion(Many()), 1);
    end;

    [Test]
    procedure CountOfWaitingDispatches()
    begin
        AssertGrowth('Count waiting dispatches', MeasureWaiting(Few()), MeasureWaiting(Many()), 0);
    end;

    local procedure MeasureInvoice(RecordCount: Integer; SharedSDS: Boolean) SqlCount: BigInteger
    var
        InvNo: Code[20];
    begin
        InvNo := CreateInvoice(RecordCount, SharedSDS);
        StartMeasuring();
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        SqlCount := StopMeasuring();
        CheckReadyLines(InvNo, RecordCount);
    end;

    local procedure MeasureRetry(RecordCount: Integer) SqlCount: BigInteger
    var
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        CreateDispatch(RecordCount, MSDSDispatch);
        MSDSDispatch.Status := MSDSDispatch.Status::Failed;
        MSDSDispatch.Modify();
        StartMeasuring();
        MSDSDispatchMgt.RetryDispatch(MSDSDispatch);
        SqlCount := StopMeasuring();
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'The dispatch must be queued.');
    end;

    local procedure MeasureRefresh(RecordCount: Integer) SqlCount: BigInteger
    var
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        CreateDispatch(RecordCount, MSDSDispatch);
        StartMeasuring();
        Assert.IsTrue(MSDSDispatchMgt.RefreshBeforeSending(MSDSDispatch), 'The dispatch must be sent.');
        SqlCount := StopMeasuring();
    end;

    local procedure MeasureEmail(RecordCount: Integer) SqlCount: BigInteger
    var
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSEmailBuilder: Codeunit "MSDS Email Builder";
        Body: Text;
        Subject: Text;
    begin
        CreateDispatch(RecordCount, MSDSDispatch);
        StartMeasuring();
        MSDSEmailBuilder.Build(MSDSDispatch, Subject, Body);
        SqlCount := StopMeasuring();
    end;

    local procedure MeasureManual(RecordCount: Integer) SqlCount: BigInteger
    var
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        SDSVersion: Record "MSDS SDS Version";
        EntryNo: Integer;
    begin
        CreateDispatch(RecordCount, MSDSDispatch);
        FilterToLines(MSDSDispatch, SDSVersion);
        StartMeasuring();
        EntryNo := MSDSDispatchMgt.CreateManualDispatch(MSDSDispatch."Customer No.", 'customer@example.com', SDSVersion);
        SqlCount := StopMeasuring();
        MSDSDispatchLine.SetRange("Dispatch Entry No.", EntryNo);
        Assert.RecordCount(MSDSDispatchLine, RecordCount);
    end;

    local procedure MeasureNewVersion(RecordCount: Integer) SqlCount: BigInteger
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        i: Integer;
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
        for i := 1 to RecordCount do begin
            CreateCustomer(Customer);
            MSDSTestLibrary.CreatePostedInvoice(Customer."No.", Item."No.", 1);
        end;
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        StartMeasuring();
        MSDSDocumentMgt.Activate(SDSVersion);
        SqlCount := StopMeasuring();
        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersion."Entry No.");
        Assert.RecordCount(MSDSDispatch, RecordCount);
    end;

    local procedure MeasureWaiting(RecordCount: Integer) SqlCount: BigInteger
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        Waiting: Integer;
        i: Integer;
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        for i := 1 to RecordCount do begin
            CreateCustomer(Customer);
            MSDSDispatchMgt.CreateInvoiceDispatch(MSDSTestLibrary.CreatePostedInvoice(Customer."No.", Item."No.", 1));
        end;
        StartMeasuring();
        Waiting := MSDSDispatchMgt.CountDispatchesWaitingForDocument(SDSVersion);
        SqlCount := StopMeasuring();
        Assert.AreEqual(RecordCount, Waiting, 'Every dispatch must wait for the SDS.');
    end;

    local procedure CreateDispatch(RecordCount: Integer; var MSDSDispatch: Record "MSDS Dispatch")
    var
        InvNo: Code[20];
    begin
        InvNo := CreateInvoice(RecordCount, false);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        CheckReadyLines(InvNo, RecordCount);
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
    end;

    local procedure CreateInvoice(RecordCount: Integer; SharedSDS: Boolean) InvNo: Code[20]
    var
        Customer: Record Customer;
        Item: Record Item;
        SalesInvoiceLine: Record "Sales Invoice Line";
        SDSVersion: Record "MSDS SDS Version";
        SDSNo: Code[20];
        i: Integer;
    begin
        SDSNo := '';
        MSDSTestLibrary.EnsureMSDSEnabled();
        CreateCustomer(Customer);
        InvNo := MSDSTestLibrary.CreatePostedInvoice(Customer."No.", '', RecordCount);
        for i := 1 to RecordCount do begin
            if (SDSNo = '') or not SharedSDS then begin
                SDSNo := MSDSTestLibrary.CreateSDS();
                MSDSTestLibrary.CreateActiveVersion(SDSNo, MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
            end;
            MSDSTestLibrary.CreateItemOfSDS(Item, SDSNo);
            SalesInvoiceLine.Get(InvNo, i * 10000);
            SalesInvoiceLine."No." := Item."No.";
            SalesInvoiceLine.Modify();
        end;
    end;

    local procedure CreateCustomer(var Customer: Record Customer)
    begin
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(MSDSTestLibrary.GetTestLanguageCode()));
    end;

    local procedure FilterToLines(MSDSDispatch: Record "MSDS Dispatch"; var SDSVersion: Record "MSDS SDS Version")
    var
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        EntryFilter: TextBuilder;
    begin
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchLine.FindSet();
        repeat
            EntryFilter.Append('|' + Format(MSDSDispatchLine."SDS Version Entry No.", 0, 9));
        until MSDSDispatchLine.Next() = 0;
        SDSVersion.SetFilter("Entry No.", EntryFilter.ToText().TrimStart('|'));
    end;

    local procedure CheckReadyLines(InvNo: Code[20]; RecordCount: Integer)
    var
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
    begin
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchLine.SetRange("Line Status", MSDSDispatchLine."Line Status"::Ready);
        Assert.RecordCount(MSDSDispatchLine, RecordCount);
    end;

    // The records that the test has just created must come from SQL, not from the cache of the server.
    local procedure StartMeasuring()
    begin
        SelectLatestVersion();
        SqlBefore := SessionInformation.SqlStatementsExecuted();
    end;

    local procedure StopMeasuring(): BigInteger
    begin
        exit(SessionInformation.SqlStatementsExecuted() - SqlBefore);
    end;

    // Five statements are left for the setup and for pages of a larger result.
    local procedure AssertGrowth(StepName: Text; SqlFew: BigInteger; SqlMany: BigInteger; MaxForEachRecord: Integer)
    begin
        Assert.IsTrue(SqlMany - SqlFew <= (Many() - Few()) * MaxForEachRecord + 5, StrSubstNo(GrowthErr, StepName, SqlFew, Few(), SqlMany, Many(), MaxForEachRecord));
    end;

    local procedure Few(): Integer
    begin
        exit(5);
    end;

    local procedure Many(): Integer
    begin
        exit(25);
    end;
}
