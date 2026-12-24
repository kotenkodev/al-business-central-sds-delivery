namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Senders;
using MsdsDispatch.Setup;
using System.TestLibraries.Utilities;
using System.Threading;

codeunit 50570 "MSDS Test Dispatch List"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSTestLibrary: Codeunit "MSDS Test Library";
        LastMessage: Text;

    [Test]
    procedure RetryHandlesOnlyFailedOfSelection()
    var
        FixedItem: Record Item;
        MissingItem: Record Item;
        SentItem: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        FixedEntryNo: Integer;
        MissingEntryNo: Integer;
        SentEntryNo: Integer;
        QueuedCount: Integer;
        FailedCount: Integer;
    begin
        FixedEntryNo := CreateDispatch(FixedItem, true);
        MSDSDispatch.Get(FixedEntryNo);
        MSDSDispatch.Status := MSDSDispatch.Status::Failed;
        MSDSDispatch.Modify();
        MissingEntryNo := CreateDispatch(MissingItem, false);
        SentEntryNo := CreateDispatch(SentItem, true);
        MSDSDispatch.Get(SentEntryNo);
        MSDSDispatch.Status := MSDSDispatch.Status::Sent;
        MSDSDispatch.Modify();

        MSDSDispatch.SetFilter("Entry No.", '%1|%2|%3', FixedEntryNo, MissingEntryNo, SentEntryNo);
        MSDSDispatchMgt.RetryDispatches(MSDSDispatch, QueuedCount, FailedCount);

        Assert.AreEqual(1, QueuedCount, 'The dispatch whose MSDS is active now must be queued.');
        Assert.AreEqual(1, FailedCount, 'The dispatch that still has no MSDS must stay failed.');
        MSDSDispatch.Reset();
        MSDSDispatch.Get(FixedEntryNo);
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'The fixed dispatch must be queued.');
        MSDSDispatch.Get(SentEntryNo);
        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'A sent dispatch must not change.');
    end;

    [Test]
    procedure RetryIsEnabledOnlyForFailedDispatch()
    var
        FailedItem: Record Item;
        QueuedItem: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        DispatchList: TestPage "MSDS Dispatch List";
        FailedEntryNo: Integer;
        QueuedEntryNo: Integer;
    begin
        FailedEntryNo := CreateDispatch(FailedItem, false);
        QueuedEntryNo := CreateDispatch(QueuedItem, true);

        DispatchList.OpenView();

        MSDSDispatch.Get(FailedEntryNo);
        DispatchList.GoToRecord(MSDSDispatch);
        Assert.IsTrue(DispatchList.Retry.Enabled(), 'Retry must be enabled for a failed dispatch.');
        Assert.AreEqual('MSDS Test Customer', DispatchList."Customer Name".Value(), 'The list must show the customer name.');
        MSDSDispatch.Get(QueuedEntryNo);
        DispatchList.GoToRecord(MSDSDispatch);
        Assert.IsFalse(DispatchList.Retry.Enabled(), 'Retry must be disabled for a queued dispatch.');
    end;

    [Test]
    [HandlerFunctions('MessageHandler')]
    procedure ProcessNowShowsResult()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        DispatchList: TestPage "MSDS Dispatch List";
        SecondInvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Stub);
        DeleteQueue();
        MSDSDispatch.Get(CreateDispatch(Item, true));
        SecondInvNo := MSDSTestLibrary.CreatePostedInvoice(MSDSDispatch."Customer No.", Item."No.", 1);
        MSDSDispatchMgt.CreateInvoiceDispatch(SecondInvNo);
        Commit();

        DispatchList.OpenView();
        DispatchList.ProcessNow.Invoke();

        Assert.AreEqual('Sent: 1. Failed: 0. Skipped: 1. Will be retried: 0.', LastMessage, 'The message must show the result.');
    end;

    [Test]
    procedure SummaryCountsDispatchThatWillBeRetried()
    var
        Item: Record Item;
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
    begin
        DeleteQueue();
        CreateDispatch(Item, true);
        ConfigureSender(Enum::"MSDS Sender Type"::Failing);
        Commit();

        MSDSDispatchProcessor.ProcessAllNow();

        ConfigureSender(Enum::"MSDS Sender Type"::Stub);
        Assert.AreEqual('Sent: 0. Failed: 0. Skipped: 0. Will be retried: 1.', MSDSDispatchProcessor.GetSummary(), 'The dispatch waits for its next attempt.');
    end;

    [Test]
    procedure SummaryExplainsWhyNothingWasSent()
    var
        MSDSSetup: Record "MSDS Setup";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Stub);
        DeleteQueue();
        Commit();

        MSDSDispatchProcessor.ProcessAllNow();
        Assert.IsTrue(MSDSDispatchProcessor.GetSummary().Contains('no queued dispatches'), 'The summary must say that the queue is empty.');

        MSDSSetup.GetSetup();
        MSDSSetup.Enabled := false;
        MSDSSetup.Modify();
        MSDSDispatchProcessor.ProcessAllNow();
        Assert.IsTrue(MSDSDispatchProcessor.GetSummary().Contains('turned off'), 'The summary must say that MSDS dispatch is off.');
        ConfigureSender(Enum::"MSDS Sender Type"::Stub);
    end;

    [MessageHandler]
    procedure MessageHandler(Message: Text[1024])
    begin
        LastMessage := Message;
    end;

    local procedure CreateDispatch(var Item: Record Item; WithDocument: Boolean): Integer
    var
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, WithDocument, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        exit(MSDSDispatch."Entry No.");
    end;

    [Test]
    procedure SendingIsStoppedWhenJobIsOnHold()
    var
        Item: Record Item;
        JobQueueEntry: Record "Job Queue Entry";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
    begin
        DeleteQueue();
        SetDispatchJobStatus(JobQueueEntry.Status::"On Hold");
        Assert.IsFalse(MSDSDispatchProcessor.IsSendingStopped(CurrentDateTime()), 'An empty queue is not a problem.');

        CreateDispatch(Item, true);

        Assert.IsTrue(MSDSDispatchProcessor.IsSendingStopped(CurrentDateTime()), 'Nothing sends the queue while the job is on hold.');
        SetDispatchJobStatus(JobQueueEntry.Status::Ready);
        Assert.IsFalse(MSDSDispatchProcessor.IsSendingStopped(CurrentDateTime()), 'A new dispatch waits for the next run of the job.');
    end;

    [Test]
    procedure SendingIsStoppedWhenDispatchWaitsLong()
    var
        Item: Record Item;
        JobQueueEntry: Record "Job Queue Entry";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
        MinuteMs: Integer;
    begin
        MinuteMs := 60 * 1000;
        DeleteQueue();
        SetDispatchJobStatus(JobQueueEntry.Status::Ready);
        CreateDispatch(Item, true);

        Assert.IsFalse(MSDSDispatchProcessor.IsSendingStopped(CurrentDateTime() + 55 * MinuteMs), 'Less than an hour is a normal wait.');
        Assert.IsTrue(MSDSDispatchProcessor.IsSendingStopped(CurrentDateTime() + 65 * MinuteMs), 'More than an hour means that sending has stopped.');
    end;

    // Modify without SetStatus, so that the test does not schedule a real job.
    local procedure SetDispatchJobStatus(NewStatus: Option)
    var
        JobQueueEntry: Record "Job Queue Entry";
        MSDSInstall: Codeunit "MSDS Install";
    begin
        MSDSInstall.EnsureJobQueueEntries();
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"MSDS Dispatch Processor");
        JobQueueEntry.FindFirst();
        JobQueueEntry.Status := NewStatus;
        JobQueueEntry.Modify();
    end;

    local procedure DeleteQueue()
    var
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        // An interrupted dispatch of the demo data would count as failed in the next run.
        MSDSDispatch.SetFilter(Status, '%1|%2', MSDSDispatch.Status::Queued, MSDSDispatch.Status::Processing);
        MSDSDispatch.DeleteAll();
    end;

    local procedure ConfigureSender(SenderType: Enum "MSDS Sender Type")
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        MSDSSetup.Enabled := true;
        MSDSSetup."Sender Type" := SenderType;
        MSDSSetup."Max Retries" := 3;
        MSDSSetup.Modify();
    end;
}
