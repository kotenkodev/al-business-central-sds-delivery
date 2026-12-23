namespace SdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using SdsDispatch.Dispatch;
using SdsDispatch.Documents;
using SdsDispatch.Senders;
using SdsDispatch.Setup;
using SdsDispatch.Test.Doubles;
using System.TestLibraries.Utilities;
using System.Threading;
using System.Utilities;

codeunit 50553 "SDS Test Processing"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure StubSenderMarksDispatchSent()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        Commit();
        Codeunit.Run(Codeunit::"SDS Dispatch Processor");

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDispatch, 1);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Sent, SDSDispatch.Status, 'Stub sender should mark dispatch Sent.');
        Assert.AreNotEqual(0DT, SDSDispatch."Sent At", 'Sent At should be populated.');
    end;

    [Test]
    procedure FailingSenderMarksFailedAfterMaxRetries()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 2);
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"SDS Dispatch Processor");

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        SDSDispatch.FindFirst();
        SDSDispatch."Next Retry At" := 0DT;
        SDSDispatch.Modify();
        Commit();

        Codeunit.Run(Codeunit::"SDS Dispatch Processor");

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Failed, SDSDispatch.Status, 'Dispatch should be Failed after Max Retries.');
        Assert.AreEqual(2, SDSDispatch."Retry Count", 'Retry Count should equal Max Retries.');
        Assert.AreNotEqual('', SDSDispatch."Error Text", 'Error Text should be recorded.');
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure FailingSenderKeepsQueuedBeforeMaxRetries()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 3);
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"SDS Dispatch Processor");

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Queued, SDSDispatch.Status, 'Dispatch should remain Queued before Max Retries.');
        Assert.AreEqual(1, SDSDispatch."Retry Count", 'Retry Count should be 1 after first failure.');
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure InvoiceStaysPostedWhenSenderFails()
    var
        Item: Record Item;
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 1);
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"SDS Dispatch Processor");

        Assert.IsTrue(SalesInvoiceHeader.Get(InvNo), 'Posted sales invoice must remain intact when sender fails.');
        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Failed, SDSDispatch.Status, 'Dispatch should be marked Failed.');
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure RetryDispatchReturnsFailedToQueuedWhenFixed()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDispatchLine: Record "SDS Dispatch Line";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, false, 1, Item, SDSDocument);
        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Failed, SDSDispatch.Status, 'Initial dispatch without SDS should be Failed.');

        SDSTestLibrary.CreateActiveDocument(Item."No.", SDSTestLibrary.GetTestLanguageCode(), 'V1', SDSDocument);

        SDSDispatchMgt.RetryDispatch(SDSDispatch);

        Assert.AreEqual(SDSDispatch.Status::Queued, SDSDispatch.Status, 'RetryDispatch should return dispatch to Queued.');
        Assert.AreEqual('', SDSDispatch."Error Text", 'Error Text should be cleared.');
        SDSDispatchLine.SetRange("Dispatch Entry No.", SDSDispatch."Entry No.");
        SDSDispatchLine.FindFirst();
        Assert.AreEqual(SDSDispatchLine."Line Status"::Ready, SDSDispatchLine."Line Status", 'Line should become Ready.');
    end;

    [Test]
    procedure InstallTwiceCreatesOneJobQueueEntryPerCodeunit()
    var
        JobQueueEntry: Record "Job Queue Entry";
        SDSInstall: Codeunit "SDS Install";
    begin
        SDSInstall.FilterSDSJobQueueEntries(JobQueueEntry);
        JobQueueEntry.DeleteAll();

        SDSInstall.RunInstall();
        SDSInstall.RunInstall();

        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"SDS Dispatch Processor");
        Assert.RecordCount(JobQueueEntry, 1);

        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"SDS Expiry Check");
        Assert.RecordCount(JobQueueEntry, 1);
    end;

    [Test]
    procedure EmailSenderFailsWithoutRecipient()
    var
        SDSDispatch: Record "SDS Dispatch";
        SDSSenderEmail: Codeunit "SDS Sender Email";
        ErrorText: Text;
        Sent: Boolean;
    begin
        SDSDispatch.Init();
        SDSDispatch."Recipient Email" := '';

        Sent := SDSSenderEmail.Send(SDSDispatch, ErrorText);

        Assert.IsFalse(Sent, 'Email sender must return false when Recipient Email is blank.');
        Assert.AreEqual('Recipient email is missing.', ErrorText, 'ErrorText should explain missing recipient.');
    end;

    [Test]
    procedure FailingSenderSetsNextRetryDelayAndSkipsUntilDue()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
        FirstNextRetryAt: DateTime;
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 3);
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"SDS Dispatch Processor");

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        SDSDispatch.FindFirst();
        Assert.AreEqual(1, SDSDispatch."Retry Count", 'Retry Count should be 1 after first failure.');
        Assert.AreNotEqual(0DT, SDSDispatch."Next Retry At", 'Next Retry At must be scheduled.');
        FirstNextRetryAt := SDSDispatch."Next Retry At";

        Codeunit.Run(Codeunit::"SDS Dispatch Processor");

        SDSDispatch.FindFirst();
        Assert.AreEqual(1, SDSDispatch."Retry Count", 'Immediate processor run must skip dispatch before Next Retry At.');
        Assert.AreEqual(FirstNextRetryAt, SDSDispatch."Next Retry At", 'Next Retry At should remain unchanged.');
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure ProcessAllNowIgnoresRetryDelay()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        SDSDispatchProcessor: Codeunit "SDS Dispatch Processor";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 3);
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"SDS Dispatch Processor");

        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
        SDSDispatchProcessor.ProcessAllNow();

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Sent, SDSDispatch.Status, 'ProcessAllNow must send immediately regardless of Next Retry At.');
        Assert.AreEqual(0DT, SDSDispatch."Next Retry At", 'Next Retry At must be cleared after successful send.');
    end;

    [Test]
    procedure RetryDispatchResetsRetryCountAfterMaxRetries()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        SDSDispatchProcessor: Codeunit "SDS Dispatch Processor";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Failing, 2);
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        Commit();
        SDSDispatchProcessor.ProcessAllNow();
        SDSDispatchProcessor.ProcessAllNow();

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        SDSDispatch.FindFirst();
        SDSDispatchMgt.RetryDispatch(SDSDispatch);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDispatch, 1);
        SDSDispatch.FindFirst();
        Assert.AreEqual(0, SDSDispatch."Retry Count", 'Retry Count should reset after Max Retries.');
        Assert.AreEqual(SDSDispatch.Status::Queued, SDSDispatch.Status, 'RetryDispatch should return dispatch to Queued after Max Retries.');
    end;

    [Test]
    procedure RetryDispatchRebuildsErrorTextWhenPartiallyFixed()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        Customer: Record Customer;
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 2);

        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, '', true, false, 1, Item, SDSDocument);
        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        SDSDispatch.FindFirst();

        Customer.Get(SDSDispatch."Customer No.");
        Customer."SDS Recipient Email" := 'fixed@example.com';
        Customer.Modify();

        SDSDispatchMgt.RetryDispatch(SDSDispatch);

        Assert.RecordCount(SDSDispatch, 1);
        Assert.AreEqual(SDSDispatch.Status::Failed, SDSDispatch.Status, 'Dispatch should remain Failed while SDS is still missing.');
        Assert.IsFalse(SDSDispatch."Error Text".Contains('No recipient email'), 'Error Text should not contain "No recipient email" after fixing the email.');
        Assert.IsTrue(SDSDispatch."Error Text".Contains('Missing SDS'), 'Error Text should contain "Missing SDS" after fixing the email.');
    end;

    [Test]
    [HandlerFunctions('AzureBlobMockHandler')]
    procedure SaveAndLoadAzureBlobWithMock()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSSetup: Record "SDS Setup";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LoadedBlob: Codeunit "Temp Blob";
        SourceBlob: Codeunit "Temp Blob";
        KeyText: Text;
        KeySecret: SecretText;
        InStr: InStream;
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 1);
        SDSSetup.GetSetup();
        SDSSetup."Storage Type" := SDSSetup."Storage Type"::AzureBlob;
        SDSSetup."Azure Storage Account" := 'devstoreaccount1';
        SDSSetup."Azure Blob Container" := 'sds-dispatch';
        SDSSetup."Azure Blob Endpoint" := 'https://mock.blob.core.windows.net/%1';
        SDSSetup.Modify();

        // Public Azurite development key, not a secret.
        KeyText := 'Eby8vdM02xNOcqFlqUwJPLlmEtlCDXJ1OUzFT50uSRZ6IFsuFq2UVErCz4I6tq/K1SZFPTOtr/KBHBeksoGMGw==';
        KeySecret := KeyText;
        SDSSetup.SetAzureStorageKey(KeySecret);

        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        SDSTestLibrary.BuildTextStream('%PDF-1.4 mock', SourceBlob, InStr);
        SDSDocumentMgt.SaveFile(SDSDocument, 'mock.pdf', InStr);

        Assert.AreNotEqual('', SDSDocument."External File Path", 'External File Path should be set after saving to Azure Blob.');
        Assert.AreEqual(SDSDocument."Storage Type"::AzureBlob, SDSDocument."Storage Type", 'Storage Type should be set to Azure Blob.');

        SDSDocumentMgt.LoadFileToTempBlob(SDSDocument, LoadedBlob);

        Assert.IsTrue(LoadedBlob.HasValue(), 'Loaded Blob should not be empty.');
        SDSSetup."Storage Type" := SDSSetup."Storage Type"::Blob;
        SDSSetup.Modify();
    end;

    [HttpClientHandler]
    procedure AzureBlobMockHandler(Request: TestHttpRequestMessage; var Response: TestHttpResponseMessage): Boolean
    begin
        case Request.RequestType() of
            HttpRequestType::Put:
                Response.HttpStatusCode := 201;
            HttpRequestType::Get:
                begin
                    Response.HttpStatusCode := 200;
                    Response.Content().WriteFrom('%PDF-1.4 mocked');
                end;
            HttpRequestType::Head:
                Response.HttpStatusCode := 200;
        end;
        exit(false);
    end;

    [Test]
    procedure OnBeforeCreateInvoiceDispatchHandledSkipsCreation()
    var
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        EventSub: Codeunit "SDS Event Mock Subscriber";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);

        EventSub.SetBlockCreate(true);
        BindSubscription(EventSub);
        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        UnbindSubscription(EventSub);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(SDSDispatch);
    end;

    [Test]
    procedure ProcessorRaisesOnAfterSentAndFailedEvents()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDispatch: Record "SDS Dispatch";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        SDSDispatchProcessor: Codeunit "SDS Dispatch Processor";
        EventSub: Codeunit "SDS Event Mock Subscriber";
        SentInvNo: Code[20];
        FailedInvNo: Code[20];
    begin
        SDSDispatch.SetRange(Status, SDSDispatch.Status::Queued);
        SDSDispatch.DeleteAll();
        BindSubscription(EventSub);

        ConfigureSender(Enum::"SDS Sender Type"::Stub, 1);
        SentInvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDispatchMgt.CreateInvoiceDispatch(SentInvNo);
        Commit();
        SDSDispatchProcessor.ProcessAllNow();

        Assert.AreEqual(1, EventSub.GetSentCount(), 'OnAfterDispatchSent must fire once.');

        ConfigureSender(Enum::"SDS Sender Type"::Failing, 1);
        FailedInvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);
        SDSDispatchMgt.CreateInvoiceDispatch(FailedInvNo);
        Commit();
        SDSDispatchProcessor.ProcessAllNow();

        UnbindSubscription(EventSub);

        Assert.AreEqual(1, EventSub.GetFailedCount(), 'OnAfterDispatchFailed must fire once.');
        Assert.IsTrue(EventSub.GetLastPermanentFailure(), 'Permanent failure flag should be true.');
        ConfigureSender(Enum::"SDS Sender Type"::Stub, 3);
    end;

    local procedure ConfigureSender(SenderType: Enum "SDS Sender Type"; MaxRetries: Integer)
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
        SDSSetup.Enabled := true;
        SDSSetup."Storage Type" := SDSSetup."Storage Type"::Blob;
        SDSSetup."Sender Type" := SenderType;
        SDSSetup."Max Retries" := MaxRetries;
        SDSSetup.Modify();
    end;
}
