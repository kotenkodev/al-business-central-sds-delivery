namespace SdsDelivery.Senders;

using SdsDelivery.Delivery;

codeunit 50525 "SDS Sender Stub" implements "SDS Sender"
{
    procedure Send(var Delivery: Record "SDS Delivery"; var ErrorText: Text): Boolean
    begin
        ErrorText := '';
        exit(true);
    end;
}
