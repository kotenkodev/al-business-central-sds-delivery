namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using MsdsDispatch.Dispatch;
using Microsoft.Sales.History;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50552 "MSDS Test Dispatch"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure PostInvoiceCreatesOneDispatchWithUniqueItems()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 3, Item, MSDSDocument);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'Dispatch should be Queued.');
        Assert.AreEqual(MSDSDispatch.Reason::Invoice, MSDSDispatch.Reason, 'Dispatch reason should be Invoice.');

        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(Item."No.", MSDSDispatchLine."Item No.", 'Dispatch line should reference the chemical item.');
        Assert.AreEqual(MSDSDispatchLine."Line Status"::Ready, MSDSDispatchLine."Line Status", 'Line status should be Ready.');
        Assert.AreEqual(MSDSDocument."Entry No.", MSDSDispatchLine."MSDS Document Entry No.", 'Line should link to Active MSDS.');
    end;

    [Test]
    procedure DispatchStoresOrderAndExternalDocumentNo()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        SalesInvoiceHeader.Get(InvNo);
        SalesInvoiceHeader."Order No." := 'SO-1001';
        SalesInvoiceHeader."External Document No." := 'PO-CUST-77';
        SalesInvoiceHeader.Modify();

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        Assert.AreEqual('SO-1001', MSDSDispatch."Order No.", 'Dispatch should store the order no. of the invoice.');
        Assert.AreEqual('PO-CUST-77', MSDSDispatch."External Document No.", 'Dispatch should store the external document no. of the invoice.');
    end;

    [Test]
    procedure ItemWithoutMSDSRequiredIsIgnored()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', false, false, 2, Item, MSDSDocument);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure MissingMSDSMarksDispatchFailed()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, false, 1, Item, MSDSDocument);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Dispatch should be Failed when MSDS is missing.');
        Assert.AreNotEqual('', MSDSDispatch."Error Text", 'Error Text should be populated.');

        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(MSDSDispatchLine."Line Status"::Missing, MSDSDispatchLine."Line Status", 'Line status should be Missing.');
        Assert.AreEqual(0, MSDSDispatchLine."MSDS Document Entry No.", 'Missing line should have Document Entry No. = 0.');
    end;

    [Test]
    procedure MissingEmailMarksDispatchFailed()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, '', true, true, 1, Item, MSDSDocument);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Dispatch should be Failed when email is blank.');
        Assert.AreNotEqual('', MSDSDispatch."Error Text", 'Error Text should explain missing email.');
    end;

    [Test]
    procedure PostingTwiceDoesNotDuplicate()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(MSDSDispatch, 1);
    end;

    [Test]
    procedure DisabledCustomerGetsNoDispatch()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(false, 'customer@example.com', true, true, 1, Item, MSDSDocument);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure PreviewPostingCreatesNoDispatch()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSSalesSubscribers: Codeunit "MSDS Sales Subscribers";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);

        MSDSSalesSubscribers.HandleAfterPostSalesDoc(InvNo, true);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;
}
