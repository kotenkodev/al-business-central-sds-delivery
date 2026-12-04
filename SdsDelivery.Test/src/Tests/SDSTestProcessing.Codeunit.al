namespace SdsDelivery.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.History;
using SdsDelivery.Delivery;
using SdsDelivery.Documents;
using SdsDelivery.Senders;
using SdsDelivery.Setup;
using System.TestLibraries.Utilities;
using System.Threading;
using Microsoft.Sales.Customer;
using System.Utilities;
using SdsDelivery.Test.Doubles;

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

    [Test]
    procedure RetryDeliveryResetsRetryCountAfterMaxRetries()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
        SDSDeliveryProcessor: Codeunit "SDS Delivery Processor";
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 2);
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);

        Commit();
        SDSDeliveryProcessor.ProcessAllNow();
        SDSDeliveryProcessor.ProcessAllNow();

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        SDSDelivery.FindFirst();
        SDSDeliveryMgt.RetryDelivery(SDSDelivery);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDelivery, 1);
        SDSDelivery.FindFirst();
        Assert.AreEqual(0, SDSDelivery."Retry Count", 'Retry Count should reset after Max Retries.');
        Assert.AreEqual(SDSDelivery.Status::Queued, SDSDelivery.Status, 'RetryDelivery should return delivery to Queued after Max Retries.');
    end;

    [Test]
    procedure RetryDeliveryRebuildsErrorTextWhenPartiallyFixed()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
        Customer: Record Customer;
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 2);

        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, '', true, false, 1, Item, SDSDocument);
        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        SDSDelivery.FindFirst();

        Customer.Get(SDSDelivery."Customer No.");
        Customer."SDS Recipient Email" := 'fixed@example.com';
        Customer.Modify();

        SDSDeliveryMgt.RetryDelivery(SDSDelivery);

        Assert.RecordCount(SDSDelivery, 1);
        Assert.AreEqual(SDSDelivery.Status::Failed, SDSDelivery.Status, 'Delivery should remain Failed while SDS is still missing.');
        Assert.IsFalse(SDSDelivery."Error Text".Contains('No recipient email'), 'Error Text should not contain "No recipient email" after fixing the email.');
        Assert.IsTrue(SDSDelivery."Error Text".Contains('Missing SDS'), 'Error Text should contain "Missing SDS" after fixing the email.');
    end;

    [Test]
    [HandlerFunctions('AzureBlobMockHandler')]
    procedure SaveAndLoadAzureBlobWithMock()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSSetup: Record "SDS Setup";
        KeyText: Text;
        KeySecret: SecretText;
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        InStr: InStream;
        LoadedBlob: Codeunit "Temp Blob";
        SourceBlob: Codeunit "Temp Blob";
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 1);
        SDSSetup.GetSetup();
        SDSSetup."Storage Type" := SDSSetup."Storage Type"::AzureBlob;
        SDSSetup."Azure Storage Account" := 'devstoreaccount1';
        SDSSetup."Azure Blob Container" := 'sds-delivery';
        SDSSetup."Azure Blob Endpoint" := 'https://mock.blob.core.windows.net/%1';
        SDSSetup.Modify();

        KeyText := 'Eby8vdM02xNOcqFlqUwJPLlmEtlCDXJ1OUzFT50uSRZ6IFsuFq2UVErCz4I6tq/K1SZFPTOtr/KBHBeksoGMGw==';
        KeySecret := KeyText;
        SDSSetup.SetAzureStorageKey(KeySecret);

        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        SDSTestLibrary.BuildTextStream('%PDF-1.4 mock', SourceBlob, InStr);
        SDSDocumentMgt.SaveFile(SDSDocument, 'mock.pdf', InStr);

        Assert.IsTrue(SDSDocument."External File Path" <> '', 'External File Path should be set after saving to Azure Blob.');
        Assert.IsTrue(SDSDocument."Storage Type" = SDSSetup."Storage Type"::AzureBlob, 'Storage Type should be set to Azure Blob.');

        SDSDocumentMgt.LoadFileToTempBlob(SDSDocument, LoadedBlob);

        Assert.IsTrue(LoadedBlob.HasValue(), 'Loaded Blob should not be empty.');
        SDSSetup."Storage Type" := SDSSetup."Storage Type"::Blob;
        SDSSetup.Modify();
    end;

    [HttpClientHandler]
    procedure AzureBlobMockHandler(Request: TestHttpRequestMessage; var Response: TestHttpResponseMessage): Boolean
    begin
        if Request.RequestType() = HttpRequestType::Put then
            Response.HttpStatusCode := 201
        else if Request.RequestType() = HttpRequestType::Get then begin
            Response.HttpStatusCode := 200;
            Response.Content().WriteFrom('%PDF-1.4 mocked');
        end
        else if Request.RequestType() = HttpRequestType::Head then Response.HttpStatusCode := 200;
        exit(false);
    end;

    [Test]
    procedure OnBeforeCreateInvoiceDeliveryHandledSkipsCreation()
    var
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        EventSub: Codeunit "SDS Event Mock Subscriber";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);

        EventSub.SetBlockCreate(true);
        BindSubscription(EventSub);
        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);
        UnbindSubscription(EventSub);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(SDSDelivery);
    end;

    [Test]
    procedure ProcessorRaisesOnAfterSentAndFailedEvents()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        SDSDeliveryProcessor: Codeunit "SDS Delivery Processor";
        EventSub: Codeunit "SDS Event Mock Subscriber";
        SentInvNo: Code[20];
        FailedInvNo: Code[20];
        SDSDelivery: Record "SDS Delivery";
    begin
        SDSDelivery.SetRange(Status, SDSDelivery.Status::Queued);
        SDSDelivery.DeleteAll();
        BindSubscription(EventSub);

        ConfigureSender(Enum::"SDS Sender Type"::Stub, 1);
        SentInvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDeliveryMgt.CreateInvoiceDelivery(SentInvNo);
        Commit();
        SDSDeliveryProcessor.ProcessAllNow();

        Assert.AreEqual(1, EventSub.GetSentCount(), 'OnAfterDeliverySent must fire once.');

        ConfigureSender(Enum::"SDS Sender Type"::Failing, 1);
        FailedInvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@xample.com', true, true, 1, Item, SDSDocument);
        SDSDeliveryMgt.CreateInvoiceDelivery(FailedInvNo);
        Commit();
        SDSDeliveryProcessor.ProcessAllNow();

        UnbindSubscription(EventSub);

        Assert.AreEqual(1, EventSub.GetFailedCount(), 'OnAfterDeliveryFailed must fire once.');
        Assert.IsTrue(EventSub.GetLastPermanentFailure(), 'Permanent failure flag should be true.');
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
    end;

    local procedure ConfigureSender(SenderType: Enum "SDS Sender Type"; MaxRetries: Integer)
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
        SDSSetup.Enabled := true;
        if SDSSetup."Storage Type" <> SDSSetup."Storage Type"::Blob then begin
            SDSSetup."Storage Type" := SDSSetup."Storage Type"::Blob;
        end;
        SDSSetup."Sender Type" := SDSSetup."Sender Type"::Stub;
        SDSSetup."Sender Type" := SenderType;
        SDSSetup."Max Retries" := MaxRetries;
        SDSSetup.Modify();
    end;
}
