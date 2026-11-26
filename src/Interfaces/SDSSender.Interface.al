interface "SDS Sender"
{
    procedure Send(var Delivery: Record "SDS Delivery"; var ErrorText: Text): Boolean;
}
