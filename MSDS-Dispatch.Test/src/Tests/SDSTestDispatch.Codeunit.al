namespace SdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using SdsDispatch.Dispatch;
using SdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50552 "SDS Test Dispatch"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure PostInvoiceCreatesOneDispatchWithUniqueItems()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDispatchLine: Record "SDS Dispatch Line";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 3, Item, SDSDocument);

        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDispatch, 1);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Queued, SDSDispatch.Status, 'Dispatch should be Queued.');
        Assert.AreEqual(SDSDispatch.Reason::Invoice, SDSDispatch.Reason, 'Dispatch reason should be Invoice.');

        SDSDispatchLine.SetRange("Dispatch Entry No.", SDSDispatch."Entry No.");
        Assert.RecordCount(SDSDispatchLine, 1);
        SDSDispatchLine.FindFirst();
        Assert.AreEqual(Item."No.", SDSDispatchLine."Item No.", 'Dispatch line should reference the chemical item.');
        Assert.AreEqual(SDSDispatchLine."Line Status"::Ready, SDSDispatchLine."Line Status", 'Line status should be Ready.');
        Assert.AreEqual(SDSDocument."Entry No.", SDSDispatchLine."SDS Document Entry No.", 'Line should link to Active SDS.');
    end;

    [Test]
    procedure ItemWithoutSDSRequiredIsIgnored()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', false, false, 2, Item, SDSDocument);

        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(SDSDispatch);
    end;

    [Test]
    procedure MissingSDSMarksDispatchFailed()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDispatchLine: Record "SDS Dispatch Line";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, false, 1, Item, SDSDocument);

        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDispatch, 1);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Failed, SDSDispatch.Status, 'Dispatch should be Failed when SDS is missing.');
        Assert.AreNotEqual('', SDSDispatch."Error Text", 'Error Text should be populated.');

        SDSDispatchLine.SetRange("Dispatch Entry No.", SDSDispatch."Entry No.");
        Assert.RecordCount(SDSDispatchLine, 1);
        SDSDispatchLine.FindFirst();
        Assert.AreEqual(SDSDispatchLine."Line Status"::Missing, SDSDispatchLine."Line Status", 'Line status should be Missing.');
        Assert.AreEqual(0, SDSDispatchLine."SDS Document Entry No.", 'Missing line should have Document Entry No. = 0.');
    end;

    [Test]
    procedure MissingEmailMarksDispatchFailed()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, '', true, true, 1, Item, SDSDocument);

        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDispatch, 1);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Failed, SDSDispatch.Status, 'Dispatch should be Failed when email is blank.');
        Assert.AreNotEqual('', SDSDispatch."Error Text", 'Error Text should explain missing email.');
    end;

    [Test]
    procedure PostingTwiceDoesNotDuplicate()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);

        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDispatch, 1);
    end;

    [Test]
    procedure DisabledCustomerGetsNoDispatch()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDispatchScenario(false, 'customer@example.com', true, true, 1, Item, SDSDocument);

        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(SDSDispatch);
    end;

    [Test]
    procedure PreviewPostingCreatesNoDispatch()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSSalesSubscribers: Codeunit "SDS Sales Subscribers";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);

        SDSSalesSubscribers.HandleAfterPostSalesDoc(InvNo, true);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(SDSDispatch);
    end;
}
