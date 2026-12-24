namespace MsdsDispatch.Dispatch;

using MsdsDispatch.Setup;

codeunit 50523 "MSDS Dispatch Processor"
{
    var
        SentCount: Integer;
        FailedCount: Integer;
        SkippedCount: Integer;
        RetryLaterCount: Integer;
        SummaryMsg: Label 'Sent: %1. Failed: %2. Skipped: %3. Will be retried: %4.', Comment = '%1 = number sent, %2 = number failed, %3 = number skipped, %4 = number that will be retried';
        NothingQueuedMsg: Label 'There are no queued dispatches.', Comment = 'Shown after Process Now when the queue is empty';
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
        SentCount := 0;
        FailedCount := 0;
        SkippedCount := 0;
        RetryLaterCount := 0;

        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then
            exit;

        Dispatch.SetRange(Status, Dispatch.Status::Queued);
        if not IgnoreRetryDelay then
            Dispatch.SetFilter("Next Retry At", '%1|<=%2', 0DT, CurrentDateTime());
        Dispatch.SetLoadFields("Entry No.");

        if Dispatch.FindSet() then
            repeat
                ProcessOne(Dispatch."Entry No.", IgnoreRetryDelay);
            until Dispatch.Next() = 0;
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
