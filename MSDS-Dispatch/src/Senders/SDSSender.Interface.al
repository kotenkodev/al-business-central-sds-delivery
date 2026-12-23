namespace SdsDispatch.Senders;

using SdsDispatch.Dispatch;

interface "SDS Sender"
{
    procedure Send(var Dispatch: Record "SDS Dispatch"; var ErrorText: Text): Boolean;
}
