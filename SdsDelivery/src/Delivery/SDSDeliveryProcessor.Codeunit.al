namespace SdsDelivery.Delivery;

using SdsDelivery.Setup;

codeunit 50523 "SDS Delivery Processor"
{
    trigger OnRun()
    var
        Delivery: Record "SDS Delivery";
    begin
        Delivery.SetRange(Status, Delivery.Status::Queued);

        if Delivery.FindSet() then
            repeat
                ProcessOne(Delivery."Entry No.");
            until Delivery.Next() = 0;
    end;

    local procedure ProcessOne(EntryNo: Integer)
    var
        Delivery: Record "SDS Delivery";
        SDSSetup: Record "SDS Setup";
    begin
        Delivery.Get(EntryNo);

        if not Codeunit.Run(Codeunit::"SDS Process Delivery", Delivery) then begin
            Delivery.Get(EntryNo);
            SDSSetup.GetSetup();
            Delivery."Error Text" := CopyStr(GetLastErrorText(), 1, MaxStrLen(Delivery."Error Text"));
            Delivery."Retry Count" += 1;

            if Delivery."Retry Count" < SDSSetup."Max Retries" then
                Delivery.Status := Delivery.Status::Queued
            else
                Delivery.Status := Delivery.Status::Failed;

            Delivery.Modify();
        end;

        Commit();
    end;
}
