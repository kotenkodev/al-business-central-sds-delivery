namespace SdsDelivery.Delivery;

using SdsDelivery.Setup;

codeunit 50523 "SDS Delivery Processor"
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
        Delivery: Record "SDS Delivery";
    begin
        Delivery.SetRange(Status, Delivery.Status::Queued);
        if not IgnoreRetryDelay then
            Delivery.SetFilter("Next Retry At", '%1|<=%2', 0DT, CurrentDateTime());

        if Delivery.FindSet() then
            repeat
                ProcessOne(Delivery."Entry No.", IgnoreRetryDelay);
            until Delivery.Next() = 0;
    end;

    local procedure ProcessOne(EntryNo: Integer; IgnoreRetryDelay: Boolean)
    var
        Delivery: Record "SDS Delivery";
        SDSSetup: Record "SDS Setup";
        SDSTelemetry: Codeunit "SDS Telemetry";
    begin
        Delivery.LockTable();
        if not Delivery.Get(EntryNo) then
            exit;
        if Delivery.Status <> Delivery.Status::Queued then
            exit;
        if (not IgnoreRetryDelay) and (Delivery."Next Retry At" <> 0DT) and (Delivery."Next Retry At" > CurrentDateTime()) then
            exit;

        Delivery.Status := Delivery.Status::Processing;
        Delivery.Modify();
        Commit();

        if not Codeunit.Run(Codeunit::"SDS Process Delivery", Delivery) then begin
            Delivery.LockTable();
            Delivery.Get(EntryNo);
            SDSSetup.GetSetup();
            Delivery."Error Text" := CopyStr(GetLastErrorText(), 1, MaxStrLen(Delivery."Error Text"));
            Delivery."Retry Count" += 1;

            if Delivery."Retry Count" < SDSSetup."Max Retries" then begin
                Delivery.Status := Delivery.Status::Queued;
                Delivery."Next Retry At" := CurrentDateTime() + (Delivery."Retry Count" * 5 * 60000);
            end else begin
                Delivery.Status := Delivery.Status::Failed;
                Delivery."Next Retry At" := 0DT;
            end;
            SDSTelemetry.LogDeliveryFailed(Delivery."Entry No.", Delivery."Retry Count", Delivery.Status = Delivery.Status::Failed);

            Delivery.Modify();
            OnAfterDeliveryFailed(Delivery, Delivery.Status = Delivery.Status::Failed);
        end else begin
            SDSTelemetry.LogDeliverySent(Delivery."Entry No.", Format(Delivery."Reason"));
            OnAfterDeliverySent(Delivery);
        end;

        Commit();
    end;

    [IntegrationEvent(false, false)]
    local procedure OnAfterDeliverySent(var Delivery: Record "SDS Delivery")
    begin
    end;

    [IntegrationEvent(false, false)]
    local procedure OnAfterDeliveryFailed(var Delivery: Record "SDS Delivery"; IsPermanentFailure: Boolean)
    begin
    end;
}
