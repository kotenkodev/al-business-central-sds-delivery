namespace MsdsDispatch.Dispatch;

using MsdsDispatch.Setup;
using System.Threading;

codeunit 50523 "MSDS Dispatch Processor"
{
    var
        SentCount: Integer;
        FailedCount: Integer;
        SkippedCount: Integer;
        RetryLaterCount: Integer;
        SummaryMsg: Label 'Sent: %1. Failed: %2. Skipped: %3. Will be retried: %4.', Comment = '%1 = number sent, %2 = number failed, %3 = number skipped, %4 = number that will be retried';
        NothingQueuedMsg: Label 'There are no queued dispatches.', Comment = 'Shown after Process Now when the queue is empty';
        InterruptedErr: Label 'Sending was interrupted. Check Sent Emails before you retry.', Comment = 'Error text of a dispatch whose session ended while it was being sent';
        TurnedOffMsg: Label 'MSDS dispatch is turned off in MSDS Setup. Nothing was sent.', Comment = 'Shown after Process Now when Enabled is off in the setup';

    trigger OnRun()
    begin
        RunQueue(false);
    end;

    procedure ProcessAllNow()
    begin
        RunQueue(true);
    end;

    /// <summary>
    /// Sends only the queued and failed dispatches of the selection. A failed one is retried first.
    /// </summary>
    procedure SendNow(var SelectedDispatch: Record "MSDS Dispatch")
    var
        Dispatch: Record "MSDS Dispatch";
        MSDSSetup: Record "MSDS Setup";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        EntryNos: List of [Integer];
        EntryNo: Integer;
    begin
        ResetCounts();
        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then
            exit;

        SelectedDispatch.SetFilter(Status, '%1|%2', SelectedDispatch.Status::Queued, SelectedDispatch.Status::Failed);
        SelectedDispatch.SetLoadFields("Entry No.");
        if SelectedDispatch.FindSet() then
            repeat
                EntryNos.Add(SelectedDispatch."Entry No.");
            until SelectedDispatch.Next() = 0;

        foreach EntryNo in EntryNos do begin
            Dispatch.Get(EntryNo);
            MSDSDispatchMgt.RetryDispatch(Dispatch);
            if Dispatch.Status = Dispatch.Status::Failed then
                CountResult(Dispatch.Status)
            else
                ProcessOne(EntryNo, true);
        end;
    end;

    /// <summary>
    /// The result of the last run, for the user who started it.
    /// </summary>
    procedure GetSummary(): Text
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then
            exit(TurnedOffMsg);
        if SentCount + FailedCount + SkippedCount + RetryLaterCount = 0 then
            exit(NothingQueuedMsg);
        exit(StrSubstNo(SummaryMsg, SentCount, FailedCount, SkippedCount, RetryLaterCount));
    end;

    /// <summary>
    /// Queued dispatches stay in the queue: the background job does not run, or a dispatch has waited for over an hour.
    /// </summary>
    procedure IsSendingStopped(AsOf: DateTime): Boolean
    var
        Dispatch: Record "MSDS Dispatch";
    begin
        Dispatch.ReadIsolation := IsolationLevel::ReadUncommitted;
        Dispatch.SetRange(Status, Dispatch.Status::Queued);
        if Dispatch.IsEmpty() then
            exit(false);
        if not IsJobActive() then
            exit(true);

        // Every retry modifies the dispatch and waits less than an hour, so the creation time would give false alarms.
        Dispatch.SetFilter(SystemModifiedAt, '<%1', AsOf - LongWaitMs());
        exit(not Dispatch.IsEmpty());
    end;

    local procedure IsJobActive(): Boolean
    var
        JobQueueEntry: Record "Job Queue Entry";
    begin
        if not JobQueueEntry.ReadPermission() then
            exit(true);
        JobQueueEntry.ReadIsolation := IsolationLevel::ReadUncommitted;
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetRange("Object ID to Run", Codeunit::"MSDS Dispatch Processor");
        JobQueueEntry.SetFilter(Status, '%1|%2', JobQueueEntry.Status::Ready, JobQueueEntry.Status::"In Process");
        exit(not JobQueueEntry.IsEmpty());
    end;

    local procedure LongWaitMs(): Integer
    begin
        exit(60 * 60 * 1000);
    end;

    local procedure ResetCounts()
    begin
        SentCount := 0;
        FailedCount := 0;
        SkippedCount := 0;
        RetryLaterCount := 0;
    end;

    local procedure CountResult(Status: Enum "MSDS Dispatch Status")
    begin
        case Status of
            Status::Sent:
                SentCount += 1;
            Status::Failed:
                FailedCount += 1;
            Status::Skipped:
                SkippedCount += 1;
            Status::Queued:
                RetryLaterCount += 1;
        end;
    end;

    local procedure RunQueue(IgnoreRetryDelay: Boolean)
    var
        Dispatch: Record "MSDS Dispatch";
        MSDSSetup: Record "MSDS Setup";
    begin
        ResetCounts();

        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then
            exit;

        FailInterruptedDispatches();

        Dispatch.SetRange(Status, Dispatch.Status::Queued);
        if not IgnoreRetryDelay then
            Dispatch.SetFilter("Next Retry At", '%1|<=%2', 0DT, CurrentDateTime());
        Dispatch.SetLoadFields("Entry No.");

        if Dispatch.FindSet() then
            repeat
                ProcessOne(Dispatch."Entry No.", IgnoreRetryDelay);
            until Dispatch.Next() = 0;
    end;

    // The email may already be out, so the user decides about the retry: a second email would be a duplicate.
    local procedure FailInterruptedDispatches()
    var
        Dispatch: Record "MSDS Dispatch";
        MSDSTelemetry: Codeunit "MSDS Telemetry";
        EntryNos: List of [Integer];
        EntryNo: Integer;
    begin
        Dispatch.SetRange(Status, Dispatch.Status::Processing);
        Dispatch.SetFilter("Processing Since", '<%1', CurrentDateTime() - InterruptedAfterMs());
        Dispatch.SetLoadFields("Entry No.");
        if Dispatch.FindSet() then
            repeat
                EntryNos.Add(Dispatch."Entry No.");
            until Dispatch.Next() = 0;
        if EntryNos.Count() = 0 then
            exit;

        Dispatch.Reset();
        Dispatch.SetLoadFields();
        foreach EntryNo in EntryNos do begin
            Dispatch.LockTable();
            Dispatch.Get(EntryNo);
            if Dispatch.Status = Dispatch.Status::Processing then begin
                Dispatch.Status := Dispatch.Status::Failed;
                Dispatch."Error Text" := InterruptedErr;
                Dispatch."Next Retry At" := 0DT;
                Dispatch.Modify();
                CountResult(Dispatch.Status);
                MSDSTelemetry.LogDispatchFailed(Dispatch."Entry No.", Dispatch."Retry Count", true);
                OnAfterDispatchFailed(Dispatch, true);
            end;
        end;
        Commit();
    end;

    local procedure InterruptedAfterMs(): Integer
    begin
        exit(60 * 60 * 1000);
    end;

    local procedure ProcessOne(EntryNo: Integer; IgnoreRetryDelay: Boolean)
    var
        Dispatch: Record "MSDS Dispatch";
        MSDSSetup: Record "MSDS Setup";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSTelemetry: Codeunit "MSDS Telemetry";
        IsPermanentFailure: Boolean;
    begin
        Dispatch.LockTable();
        if not Dispatch.Get(EntryNo) then
            exit;
        if Dispatch.Status <> Dispatch.Status::Queued then
            exit;
        if (not IgnoreRetryDelay) and (Dispatch."Next Retry At" > CurrentDateTime()) then
            exit;

        if not MSDSDispatchMgt.RefreshBeforeSending(Dispatch) then begin
            CountResult(Dispatch.Status);
            if Dispatch.Status = Dispatch.Status::Failed then begin
                MSDSTelemetry.LogDispatchFailed(Dispatch."Entry No.", Dispatch."Retry Count", true);
                OnAfterDispatchFailed(Dispatch, true);
            end;
            Commit();
            exit;
        end;

        Dispatch.Status := Dispatch.Status::Processing;
        Dispatch."Processing Since" := CurrentDateTime();
        Dispatch.Modify();
        Commit();

        if not Codeunit.Run(Codeunit::"MSDS Process Dispatch", Dispatch) then begin
            Dispatch.LockTable();
            Dispatch.Get(EntryNo);
            MSDSSetup.GetSetup();
            Dispatch."Error Text" := CopyStr(GetLastErrorText(), 1, MaxStrLen(Dispatch."Error Text"));
            Dispatch."Retry Count" += 1;

            if Dispatch."Retry Count" < MSDSSetup."Max Retries" then begin
                Dispatch.Status := Dispatch.Status::Queued;
                Dispatch."Next Retry At" := CurrentDateTime() + Dispatch."Retry Count" * RetryDelayStepMs();
            end else begin
                Dispatch.Status := Dispatch.Status::Failed;
                Dispatch."Next Retry At" := 0DT;
            end;
            Dispatch.Modify();

            IsPermanentFailure := Dispatch.Status = Dispatch.Status::Failed;
            MSDSTelemetry.LogDispatchFailed(Dispatch."Entry No.", Dispatch."Retry Count", IsPermanentFailure);
            OnAfterDispatchFailed(Dispatch, IsPermanentFailure);
        end else begin
            MSDSTelemetry.LogDispatchSent(Dispatch."Entry No.", Format(Dispatch.Reason));
            OnAfterDispatchSent(Dispatch);
        end;
        CountResult(Dispatch.Status);

        Commit();
    end;

    local procedure RetryDelayStepMs(): Integer
    begin
        // Linear back-off: 5, 10, 15... minutes after each failed attempt.
        exit(5 * 60 * 1000);
    end;

    [IntegrationEvent(false, false)]
    local procedure OnAfterDispatchSent(var Dispatch: Record "MSDS Dispatch")
    begin
    end;

    [IntegrationEvent(false, false)]
    local procedure OnAfterDispatchFailed(var Dispatch: Record "MSDS Dispatch"; IsPermanentFailure: Boolean)
    begin
    end;
}
