namespace SdsDelivery.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.History;
using SdsDelivery.Delivery;
using SdsDelivery.Documents;
using SdsDelivery.Senders;
using SdsDelivery.Setup;
using System.TestLibraries.Utilities;
using System.Threading;

codeunit 50553 "SDS Test Processing"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure StubSenderMarksDeliverySent()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);

        Commit();
        Codeunit.Run(Codeunit::"SDS Delivery Processor");

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDelivery, 1);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Sent, SDSDelivery.Status, 'Stub sender should mark delivery Sent.');
        Assert.AreNotEqual(0DT, SDSDelivery."Sent At", 'Sent At should be populated.');
    end;

    [Test]
    procedure FailingSenderMarksFailedAfterMaxRetries()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 2);
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"SDS Delivery Processor");

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        SDSDelivery.FindFirst();
        SDSDelivery."Next Retry At" := 0DT;
        SDSDelivery.Modify();
        Commit();

        Codeunit.Run(Codeunit::"SDS Delivery Processor");

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Failed, SDSDelivery.Status, 'Delivery should be Failed after Max Retries.');
        Assert.AreEqual(2, SDSDelivery."Retry Count", 'Retry Count should equal Max Retries.');
        Assert.AreNotEqual('', SDSDelivery."Error Text", 'Error Text should be recorded.');
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure FailingSenderKeepsQueuedBeforeMaxRetries()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 3);
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"SDS Delivery Processor");

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Queued, SDSDelivery.Status, 'Delivery should remain Queued before Max Retries.');
        Assert.AreEqual(1, SDSDelivery."Retry Count", 'Retry Count should be 1 after first failure.');
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure InvoiceStaysPostedWhenSenderFails()
    var
        Item: Record Item;
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 1);
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"SDS Delivery Processor");

        Assert.IsTrue(SalesInvoiceHeader.Get(InvNo), 'Posted sales invoice must remain intact when sender fails.');
        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Failed, SDSDelivery.Status, 'Delivery should be marked Failed.');
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure RetryDeliveryReturnsFailedToQueuedWhenFixed()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDeliveryLine: Record "SDS Delivery Line";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, false, 1, Item, SDSDocument);
        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Failed, SDSDelivery.Status, 'Initial delivery without SDS should be Failed.');

        SDSTestLibrary.CreateDocument(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        SDSDocumentMgt.Activate(SDSDocument);

        SDSDeliveryMgt.RetryDelivery(SDSDelivery);

        Assert.AreEqual(SDSDelivery.Status::Queued, SDSDelivery.Status, 'RetryDelivery should return delivery to Queued.');
        Assert.AreEqual('', SDSDelivery."Error Text", 'Error Text should be cleared.');
        SDSDeliveryLine.SetRange("Delivery Entry No.", SDSDelivery."Entry No.");
        SDSDeliveryLine.FindFirst();
        Assert.AreEqual(SDSDeliveryLine."Line Status"::Ready, SDSDeliveryLine."Line Status", 'Line should become Ready.');
    end;

    [Test]
    procedure InstallTwiceCreatesOneJobQueueEntryPerCodeunit()
    var
        JobQueueEntry: Record "Job Queue Entry";
        SDSInstall: Codeunit "SDS Install";
    begin
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetFilter("Object ID to Run", '%1|%2', Codeunit::"SDS Delivery Processor", Codeunit::"SDS Expiry Check");
        JobQueueEntry.DeleteAll();

        SDSInstall.RunInstall();
        SDSInstall.RunInstall();

        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"SDS Delivery Processor");
        Assert.RecordCount(JobQueueEntry, 1);

        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"SDS Expiry Check");
        Assert.RecordCount(JobQueueEntry, 1);
    end;

    [Test]
    procedure EmailSenderFailsWithoutRecipient()
    var
        SDSDelivery: Record "SDS Delivery";
        SDSSenderEmail: Codeunit "SDS Sender Email";
        ErrorText: Text;
        Sent: Boolean;
    begin
        SDSDelivery.Init();
        SDSDelivery."Recipient Email" := '';

        Sent := SDSSenderEmail.Send(SDSDelivery, ErrorText);

        Assert.IsFalse(Sent, 'Email sender must return false when Recipient Email is blank.');
        Assert.AreEqual('Recipient email is missing.', ErrorText, 'ErrorText should explain missing recipient.');
    end;

    [Test]
    procedure FailingSenderSetsNextRetryDelayAndSkipsUntilDue()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
        FirstNextRetryAt: DateTime;
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 3);
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"SDS Delivery Processor");

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        SDSDelivery.FindFirst();
        Assert.AreEqual(1, SDSDelivery."Retry Count", 'Retry Count should be 1 after first failure.');
        Assert.AreNotEqual(0DT, SDSDelivery."Next Retry At", 'Next Retry At must be scheduled.');
        FirstNextRetryAt := SDSDelivery."Next Retry At";

        Codeunit.Run(Codeunit::"SDS Delivery Processor");

        SDSDelivery.FindFirst();
        Assert.AreEqual(1, SDSDelivery."Retry Count", 'Immediate processor run must skip delivery before Next Retry At.');
        Assert.AreEqual(FirstNextRetryAt, SDSDelivery."Next Retry At", 'Next Retry At should remain unchanged.');
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure ProcessAllNowIgnoresRetryDelay()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        SDSDeliveryProcessor: Codeunit "SDS Delivery Processor";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 3);
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"SDS Delivery Processor");

        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
        SDSDeliveryProcessor.ProcessAllNow();

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Sent, SDSDelivery.Status, 'ProcessAllNow must send immediately regardless of Next Retry At.');
        Assert.AreEqual(0DT, SDSDelivery."Next Retry At", 'Next Retry At must be cleared after successful send.');
    end;

    local procedure ConfigureSender(SenderType: Enum "SDS Sender Type"; MaxRetries: Integer)
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
        SDSSetup.Enabled := true;
        SDSSetup."Sender Type" := SenderType;
        SDSSetup."Max Retries" := MaxRetries;
        SDSSetup.Modify();
    end;
}
