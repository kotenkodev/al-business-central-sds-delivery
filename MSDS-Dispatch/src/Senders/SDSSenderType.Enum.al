namespace SdsDispatch.Senders;

enum 50510 "SDS Sender Type" implements "SDS Sender"
{
    Extensible = true;
    Caption = 'SDS Sender Type';

    value(1; Email)
    {
        Caption = 'Email';
        Implementation = "SDS Sender" = "SDS Sender Email";
    }
}
