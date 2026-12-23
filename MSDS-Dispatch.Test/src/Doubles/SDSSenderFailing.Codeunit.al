namespace SdsDispatch.Test.Doubles;

using SdsDispatch.Dispatch;
using SdsDispatch.Senders;

codeunit 50557 "SDS Sender Failing" implements "SDS Sender"
{
    procedure Send(var Dispatch: Record "SDS Dispatch"; var ErrorText: Text): Boolean
    begin
        ErrorText := 'Simulated failure';
        exit(false);
    end;
}
