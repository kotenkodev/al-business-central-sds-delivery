namespace SdsDelivery.Test.Doubles;

using SdsDelivery.Delivery;
using SdsDelivery.Senders;

codeunit 50557 "SDS Sender Failing" implements "SDS Sender"
{
    procedure Send(var Delivery: Record "SDS Delivery"; var ErrorText: Text): Boolean
    begin
        ErrorText := 'Simulated failure';
        exit(false);
    end;
}
