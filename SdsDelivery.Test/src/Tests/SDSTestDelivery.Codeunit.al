namespace SdsDelivery.Test.Tests;

using Microsoft.Inventory.Item;
using SdsDelivery.Delivery;
using SdsDelivery.Documents;
using System.TestLibraries.Utilities;

codeunit 50552 "SDS Test Delivery"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure PostInvoiceCreatesOneDeliveryWithUniqueItems()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDeliveryLine: Record "SDS Delivery Line";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 3, Item, SDSDocument);

        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDelivery, 1);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Queued, SDSDelivery.Status, 'Delivery should be Queued.');
        Assert.AreEqual(SDSDelivery.Reason::Invoice, SDSDelivery.Reason, 'Delivery reason should be Invoice.');

        SDSDeliveryLine.SetRange("Delivery Entry No.", SDSDelivery."Entry No.");
        Assert.RecordCount(SDSDeliveryLine, 1);
        SDSDeliveryLine.FindFirst();
        Assert.AreEqual(Item."No.", SDSDeliveryLine."Item No.", 'Delivery line should reference the chemical item.');
        Assert.AreEqual(SDSDeliveryLine."Line Status"::Ready, SDSDeliveryLine."Line Status", 'Line status should be Ready.');
        Assert.AreEqual(SDSDocument."Entry No.", SDSDeliveryLine."SDS Document Entry No.", 'Line should link to Active SDS.');
    end;

    [Test]
    procedure ItemWithoutSDSRequiredIsIgnored()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', false, false, 2, Item, SDSDocument);

        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(SDSDelivery);
    end;

    [Test]
    procedure MissingSDSMarksDeliveryFailed()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDeliveryLine: Record "SDS Delivery Line";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, false, 1, Item, SDSDocument);

        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDelivery, 1);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Failed, SDSDelivery.Status, 'Delivery should be Failed when SDS is missing.');
        Assert.AreNotEqual('', SDSDelivery."Error Text", 'Error Text should be populated.');

        SDSDeliveryLine.SetRange("Delivery Entry No.", SDSDelivery."Entry No.");
        Assert.RecordCount(SDSDeliveryLine, 1);
        SDSDeliveryLine.FindFirst();
        Assert.AreEqual(SDSDeliveryLine."Line Status"::Missing, SDSDeliveryLine."Line Status", 'Line status should be Missing.');
        Assert.AreEqual(0, SDSDeliveryLine."SDS Document Entry No.", 'Missing line should have Document Entry No. = 0.');
    end;

    [Test]
    procedure MissingEmailMarksDeliveryFailed()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, '', true, true, 1, Item, SDSDocument);

        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDelivery, 1);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Failed, SDSDelivery.Status, 'Delivery should be Failed when email is blank.');
        Assert.AreNotEqual('', SDSDelivery."Error Text", 'Error Text should explain missing email.');
    end;

    [Test]
    procedure PostingTwiceDoesNotDuplicate()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);

        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);
        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDelivery, 1);
    end;

    [Test]
    procedure DisabledCustomerGetsNoDelivery()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(false, 'customer@example.com', true, true, 1, Item, SDSDocument);

        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(SDSDelivery);
    end;

    [Test]
    procedure PreviewPostingCreatesNoDelivery()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSSalesSubscribers: Codeunit "SDS Sales Subscribers";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);

        SDSSalesSubscribers.HandleAfterPostSalesDoc(InvNo, true);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(SDSDelivery);
    end;
}
