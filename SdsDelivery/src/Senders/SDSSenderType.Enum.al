namespace SdsDelivery.Senders;

enum 50510 "SDS Sender Type" implements "SDS Sender"
{
    Extensible = true;
    Caption = 'SDS Sender Type';

    value(0; Stub)
    {
        Caption = 'Stub';
        Implementation = "SDS Sender" = "SDS Sender Stub";
    }
    value(1; Email)
    {
        Caption = 'Email';
        Implementation = "SDS Sender" = "SDS Sender Email";
    }
}
