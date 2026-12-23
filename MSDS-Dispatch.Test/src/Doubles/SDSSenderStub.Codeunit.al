namespace SdsDispatch.Test.Doubles;

using SdsDispatch.Dispatch;
using SdsDispatch.Senders;

codeunit 50562 "SDS Sender Stub" implements "SDS Sender"
{
    procedure Send(var Dispatch: Record "SDS Dispatch"; var ErrorText: Text): Boolean
    begin
        ErrorText := '';
        exit(true);
    end;
}
