namespace SdsDispatch.Dispatch;

using SdsDispatch.Setup;

codeunit 50523 "SDS Dispatch Processor"
{
    trigger OnRun()
    begin
        RunQueue(false);
    end;

    procedure ProcessAllNow()
    begin
        RunQueue(true);
    end;

    local procedure RunQueue(IgnoreRetryDelay: Boolean)
    var
        Dispatch: Record "SDS Dispatch";
    begin
        Dispatch.SetRange(Status, Dispatch.Status::Queued);
        if not IgnoreRetryDelay then
            Dispatch.SetFilter("Next Retry At", '%1|<=%2', 0DT, CurrentDateTime());

        if Dispatch.FindSet() then
            repeat
                ProcessOne(Dispatch."Entry No.", IgnoreRetryDelay);
            until Dispatch.Next() = 0;
    end;

    local procedure ProcessOne(EntryNo: Integer; IgnoreRetryDelay: Boolean)
    var
        Dispatch: Record "SDS Dispatch";
        SDSSetup: Record "SDS Setup";
        SDSTelemetry: Codeunit "SDS Telemetry";
        IsPermanentFailure: Boolean;
    begin
        Dispatch.LockTable();
        if not Dispatch.Get(EntryNo) then
            exit;
        if Dispatch.Status <> Dispatch.Status::Queued then
            exit;
        if (not IgnoreRetryDelay) and (Dispatch."Next Retry At" > CurrentDateTime()) then
            exit;

        Dispatch.Status := Dispatch.Status::Processing;
        Dispatch.Modify();
        Commit();

        if not Codeunit.Run(Codeunit::"SDS Process Dispatch", Dispatch) then begin
            Dispatch.LockTable();
            Dispatch.Get(EntryNo);
            SDSSetup.GetSetup();
            Dispatch."Error Text" := CopyStr(GetLastErrorText(), 1, MaxStrLen(Dispatch."Error Text"));
            Dispatch."Retry Count" += 1;

            if Dispatch."Retry Count" < SDSSetup."Max Retries" then begin
                Dispatch.Status := Dispatch.Status::Queued;
                Dispatch."Next Retry At" := CurrentDateTime() + Dispatch."Retry Count" * RetryDelayStepMs();
            end else begin
                Dispatch.Status := Dispatch.Status::Failed;
                Dispatch."Next Retry At" := 0DT;
            end;
            Dispatch.Modify();

            IsPermanentFailure := Dispatch.Status = Dispatch.Status::Failed;
            SDSTelemetry.LogDispatchFailed(Dispatch."Entry No.", Dispatch."Retry Count", IsPermanentFailure);
            OnAfterDispatchFailed(Dispatch, IsPermanentFailure);
        end else begin
            SDSTelemetry.LogDispatchSent(Dispatch."Entry No.", Format(Dispatch.Reason));
            OnAfterDispatchSent(Dispatch);
        end;

        Commit();
    end;

    local procedure RetryDelayStepMs(): Integer
    begin
        // Linear back-off: 5, 10, 15... minutes after each failed attempt.
        exit(5 * 60 * 1000);
    end;

    [IntegrationEvent(false, false)]
    local procedure OnAfterDispatchSent(var Dispatch: Record "SDS Dispatch")
    begin
    end;

    [IntegrationEvent(false, false)]
    local procedure OnAfterDispatchFailed(var Dispatch: Record "SDS Dispatch"; IsPermanentFailure: Boolean)
    begin
    end;
}
