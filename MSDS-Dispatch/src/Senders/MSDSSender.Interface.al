namespace MsdsDispatch.Senders;

using MsdsDispatch.Dispatch;

interface "MSDS Sender"
{
    procedure Send(var Dispatch: Record "MSDS Dispatch"; var ErrorText: Text): Boolean;
}
