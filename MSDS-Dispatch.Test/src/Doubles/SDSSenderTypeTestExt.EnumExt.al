namespace SdsDispatch.Test.Doubles;

using SdsDispatch.Senders;

enumextension 50558 "SDS Sender Type Test Ext" extends "SDS Sender Type"
{
    value(50550; Failing)
    {
        Caption = 'Failing';
        Implementation = "SDS Sender" = "SDS Sender Failing";
    }
    value(50551; Stub)
    {
        Caption = 'Stub';
        Implementation = "SDS Sender" = "SDS Sender Stub";
    }
}
