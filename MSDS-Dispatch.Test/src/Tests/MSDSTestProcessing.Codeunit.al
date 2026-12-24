namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Senders;
using MsdsDispatch.Setup;
using MsdsDispatch.Test.Doubles;
using System.TestLibraries.Utilities;
using System.Threading;
using System.Utilities;

codeunit 50553 "MSDS Test Processing"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure StubSenderMarksDispatchSent()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        Commit();
        Codeunit.Run(Codeunit::"MSDS Dispatch Processor");

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'Stub sender should mark dispatch Sent.');
        Assert.AreNotEqual(0DT, MSDSDispatch."Sent At", 'Sent At should be populated.');
    end;

    [Test]
    procedure FailingSenderMarksFailedAfterMaxRetries()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Failing, 2);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"MSDS Dispatch Processor");

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        MSDSDispatch."Next Retry At" := 0DT;
        MSDSDispatch.Modify();
        Commit();

        Codeunit.Run(Codeunit::"MSDS Dispatch Processor");

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Dispatch should be Failed after Max Retries.');
        Assert.AreEqual(2, MSDSDispatch."Retry Count", 'Retry Count should equal Max Retries.');
        Assert.AreNotEqual('', MSDSDispatch."Error Text", 'Error Text should be recorded.');
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure FailingSenderKeepsQueuedBeforeMaxRetries()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Failing, 3);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"MSDS Dispatch Processor");

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'Dispatch should remain Queued before Max Retries.');
        Assert.AreEqual(1, MSDSDispatch."Retry Count", 'Retry Count should be 1 after first failure.');
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure InvoiceStaysPostedWhenSenderFails()
    var
        Item: Record Item;
        SalesInvoiceHeader: Record "Sales Invoice Header";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Failing, 1);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"MSDS Dispatch Processor");

        Assert.IsTrue(SalesInvoiceHeader.Get(InvNo), 'Posted sales invoice must remain intact when sender fails.');
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Dispatch should be marked Failed.');
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure ActivatingMissingMSDSQueuesFailedDispatch()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, false, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Initial dispatch without MSDS should be Failed.');

        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', MSDSDocument);

        MSDSDispatch.Get(MSDSDispatch."Entry No.");
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'Activating the missing MSDS should return the dispatch to Queued.');
        Assert.AreEqual('', MSDSDispatch."Error Text", 'Error Text should be cleared.');
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(MSDSDispatchLine."Line Status"::Ready, MSDSDispatchLine."Line Status", 'Line should become Ready.');
    end;

    [Test]
    procedure InstallTwiceCreatesOneJobQueueEntryPerCodeunit()
    var
        JobQueueEntry: Record "Job Queue Entry";
        MSDSInstall: Codeunit "MSDS Install";
    begin
        MSDSInstall.FilterMSDSJobQueueEntries(JobQueueEntry);
        JobQueueEntry.DeleteAll();

        MSDSInstall.RunInstall();
        MSDSInstall.RunInstall();

        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"MSDS Dispatch Processor");
        Assert.RecordCount(JobQueueEntry, 1);

        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"MSDS Expiry Check");
        Assert.RecordCount(JobQueueEntry, 1);
    end;

    [Test]
    procedure EmailSenderFailsWithoutRecipient()
    var
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSSenderEmail: Codeunit "MSDS Sender Email";
        ErrorText: Text;
        Sent: Boolean;
    begin
        MSDSDispatch.Init();
        MSDSDispatch."Recipient Email" := '';

        Sent := MSDSSenderEmail.Send(MSDSDispatch, ErrorText);

        Assert.IsFalse(Sent, 'Email sender must return false when Recipient Email is blank.');
        Assert.AreEqual('Recipient email is missing.', ErrorText, 'ErrorText should explain missing recipient.');
    end;

    [Test]
    procedure FailingSenderSetsNextRetryDelayAndSkipsUntilDue()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
        FirstNextRetryAt: DateTime;
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Failing, 3);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"MSDS Dispatch Processor");

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(1, MSDSDispatch."Retry Count", 'Retry Count should be 1 after first failure.');
        Assert.AreNotEqual(0DT, MSDSDispatch."Next Retry At", 'Next Retry At must be scheduled.');
        FirstNextRetryAt := MSDSDispatch."Next Retry At";

        Codeunit.Run(Codeunit::"MSDS Dispatch Processor");

        MSDSDispatch.FindFirst();
        Assert.AreEqual(1, MSDSDispatch."Retry Count", 'Immediate processor run must skip dispatch before Next Retry At.');
        Assert.AreEqual(FirstNextRetryAt, MSDSDispatch."Next Retry At", 'Next Retry At should remain unchanged.');
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
    end;

    [Test]
    procedure ProcessAllNowIgnoresRetryDelay()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Failing, 3);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        Commit();

        Codeunit.Run(Codeunit::"MSDS Dispatch Processor");

        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
        MSDSDispatchProcessor.ProcessAllNow();

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'ProcessAllNow must send immediately regardless of Next Retry At.');
        Assert.AreEqual(0DT, MSDSDispatch."Next Retry At", 'Next Retry At must be cleared after successful send.');
    end;

    [Test]
    procedure DisabledMSDSKeepsQueuedDispatchesUnsent()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSSetup: Record "MSDS Setup";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        MSDSSetup.GetSetup();
        MSDSSetup.Enabled := false;
        MSDSSetup.Modify();
        Commit();

        Codeunit.Run(Codeunit::"MSDS Dispatch Processor");
        MSDSDispatchProcessor.ProcessAllNow();

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'A queued dispatch must not be sent while MSDS is disabled.');
        Assert.AreEqual(0DT, MSDSDispatch."Sent At", 'Sent At must stay empty while MSDS is disabled.');

        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
        MSDSDispatchProcessor.ProcessAllNow();

        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'The dispatch must be sent once MSDS is enabled again.');
    end;

    [Test]
    procedure RetryDispatchResetsRetryCountAfterMaxRetries()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Failing, 2);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        Commit();
        MSDSDispatchProcessor.ProcessAllNow();
        MSDSDispatchProcessor.ProcessAllNow();

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        MSDSDispatchMgt.RetryDispatch(MSDSDispatch);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(0, MSDSDispatch."Retry Count", 'Retry Count should reset after Max Retries.');
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'RetryDispatch should return dispatch to Queued after Max Retries.');
    end;

    [Test]
    procedure RetryDispatchRebuildsErrorTextWhenPartiallyFixed()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        Customer: Record Customer;
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 2);

        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, '', true, false, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();

        Customer.Get(MSDSDispatch."Customer No.");
        Customer."E-Mail" := 'fixed@example.com';
        Customer.Modify();

        MSDSDispatchMgt.RetryDispatch(MSDSDispatch);

        Assert.RecordCount(MSDSDispatch, 1);
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Dispatch should remain Failed while MSDS is still missing.');
        Assert.IsFalse(MSDSDispatch."Error Text".Contains('No recipient email'), 'Error Text should not contain "No recipient email" after fixing the email.');
        Assert.IsTrue(MSDSDispatch."Error Text".Contains('Missing MSDS'), 'Error Text should contain "Missing MSDS" after fixing the email.');
    end;

    [Test]
    [HandlerFunctions('AzureBlobMockHandler')]
    procedure SaveAndLoadAzureBlobWithMock()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSSetup: Record "MSDS Setup";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LoadedBlob: Codeunit "Temp Blob";
        SourceBlob: Codeunit "Temp Blob";
        KeyText: Text;
        KeySecret: SecretText;
        InStr: InStream;
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 1);
        MSDSSetup.GetSetup();
        MSDSSetup."Storage Type" := MSDSSetup."Storage Type"::AzureBlob;
        MSDSSetup."Azure Storage Account" := 'devstoreaccount1';
        MSDSSetup."Azure Blob Container" := 'msds-dispatch';
        MSDSSetup."Azure Blob Endpoint" := 'https://mock.blob.core.windows.net/%1';
        MSDSSetup.Modify();

        // Public Azurite development key, not a secret.
        KeyText := 'Eby8vdM02xNOcqFlqUwJPLlmEtlCDXJ1OUzFT50uSRZ6IFsuFq2UVErCz4I6tq/K1SZFPTOtr/KBHBeksoGMGw==';
        KeySecret := KeyText;
        MSDSSetup.SetAzureStorageKey(KeySecret);

        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 mock', SourceBlob, InStr);
        MSDSDocumentMgt.SaveFile(MSDSDocument, 'mock.pdf', InStr);

        Assert.AreNotEqual('', MSDSDocument."External File Path", 'External File Path should be set after saving to Azure Blob.');
        Assert.AreEqual(MSDSDocument."Storage Type"::AzureBlob, MSDSDocument."Storage Type", 'Storage Type should be set to Azure Blob.');

        MSDSDocumentMgt.LoadFileToTempBlob(MSDSDocument, LoadedBlob);

        Assert.IsTrue(LoadedBlob.HasValue(), 'Loaded Blob should not be empty.');
        MSDSSetup."Storage Type" := MSDSSetup."Storage Type"::Blob;
        MSDSSetup.Modify();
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
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        EventSub: Codeunit "MSDS Event Mock Subscriber";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);

        EventSub.SetBlockCreate(true);
        BindSubscription(EventSub);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        UnbindSubscription(EventSub);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure ProcessorRaisesOnAfterSentAndFailedEvents()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
        EventSub: Codeunit "MSDS Event Mock Subscriber";
        SentInvNo: Code[20];
        FailedInvNo: Code[20];
    begin
        MSDSDispatch.SetRange(Status, MSDSDispatch.Status::Queued);
        MSDSDispatch.DeleteAll();
        BindSubscription(EventSub);

        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 1);
        SentInvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(SentInvNo);
        Commit();
        MSDSDispatchProcessor.ProcessAllNow();

        Assert.AreEqual(1, EventSub.GetSentCount(), 'OnAfterDispatchSent must fire once.');

        ConfigureSender(Enum::"MSDS Sender Type"::Failing, 1);
        FailedInvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(FailedInvNo);
        Commit();
        MSDSDispatchProcessor.ProcessAllNow();

        UnbindSubscription(EventSub);

        Assert.AreEqual(1, EventSub.GetFailedCount(), 'OnAfterDispatchFailed must fire once.');
        Assert.IsTrue(EventSub.GetLastPermanentFailure(), 'Permanent failure flag should be true.');
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
    end;

    local procedure ConfigureSender(SenderType: Enum "MSDS Sender Type"; MaxRetries: Integer)
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        MSDSSetup.Enabled := true;
        MSDSSetup."Storage Type" := MSDSSetup."Storage Type"::Blob;
        MSDSSetup."Sender Type" := SenderType;
        MSDSSetup."Max Retries" := MaxRetries;
        MSDSSetup.Modify();
    end;
}
