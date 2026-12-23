namespace MsdsDispatch.Test.Doubles;

using MsdsDispatch.Senders;

enumextension 50558 "MSDS Sender Type Test Ext" extends "MSDS Sender Type"
{
    value(50550; Failing)
    {
        Caption = 'Failing';
        Implementation = "MSDS Sender" = "MSDS Sender Failing";
    }
    value(50551; Stub)
    {
        Caption = 'Stub';
        Implementation = "MSDS Sender" = "MSDS Sender Stub";
    }
}
