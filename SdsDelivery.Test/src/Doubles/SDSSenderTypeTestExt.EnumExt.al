namespace SdsDelivery.Test.Doubles;

using SdsDelivery.Senders;

enumextension 50558 "SDS Sender Type Test Ext" extends "SDS Sender Type"
{
    value(50550; Failing)
    {
        Caption = 'Failing';
        Implementation = "SDS Sender" = "SDS Sender Failing";
    }
}
