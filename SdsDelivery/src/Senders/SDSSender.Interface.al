namespace SdsDelivery.Senders;

using SdsDelivery.Delivery;

interface "SDS Sender"
{
    procedure Send(var Delivery: Record "SDS Delivery"; var ErrorText: Text): Boolean;
}
