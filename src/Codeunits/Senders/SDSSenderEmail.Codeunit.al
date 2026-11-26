codeunit 50526 "SDS Sender Email" implements "SDS Sender"
{
    var
        NotImplementedErr: Label 'Email sender is not implemented yet.', Comment = 'Error returned before Stage 7 email implementation.';

    procedure Send(var Delivery: Record "SDS Delivery"; var ErrorText: Text): Boolean
    begin
        ErrorText := NotImplementedErr;
        exit(false);
    end;
}
