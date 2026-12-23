namespace MsdsDispatch.Test.Doubles;

using MsdsDispatch.Dispatch;
using MsdsDispatch.Senders;

codeunit 50562 "MSDS Sender Stub" implements "MSDS Sender"
{
    procedure Send(var Dispatch: Record "MSDS Dispatch"; var ErrorText: Text): Boolean
    begin
        ErrorText := '';
        exit(true);
    end;
}
