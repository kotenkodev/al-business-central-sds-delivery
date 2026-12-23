namespace MsdsDispatch.Test.Doubles;

using MsdsDispatch.Dispatch;
using MsdsDispatch.Senders;

codeunit 50557 "MSDS Sender Failing" implements "MSDS Sender"
{
    procedure Send(var Dispatch: Record "MSDS Dispatch"; var ErrorText: Text): Boolean
    begin
        ErrorText := 'Simulated failure';
        exit(false);
    end;
}
