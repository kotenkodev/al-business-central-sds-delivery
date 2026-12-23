namespace MsdsDispatch.Senders;

enum 50510 "MSDS Sender Type" implements "MSDS Sender"
{
    Extensible = true;
    Caption = 'MSDS Sender Type';

    value(1; Email)
    {
        Caption = 'Email';
        Implementation = "MSDS Sender" = "MSDS Sender Email";
    }
}
