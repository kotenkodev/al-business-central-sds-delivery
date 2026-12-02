namespace SdsDelivery.Delivery;

using SdsDelivery.Senders;
using SdsDelivery.Setup;

codeunit 50524 "SDS Process Delivery"
{
    TableNo = "SDS Delivery";

    trigger OnRun()
    var
        SDSSetup: Record "SDS Setup";
        Sender: Interface "SDS Sender";
        ErrorText: Text;
    begin
        SDSSetup.GetSetup();

        Sender := SDSSetup."Sender Type";

        if not Sender.Send(Rec, ErrorText) then
            Error(ErrorText)
        else begin

            Rec.Status := Rec.Status::Sent;
            Rec."Sent At" := CurrentDateTime();
            Rec."Error Text" := '';
            Rec."Next Retry At" := 0DT;
            Rec.Modify();
        end;

    end;
}
