namespace MsdsDispatch.Dispatch;

enum 50509 "MSDS Line Status"
{
    value(0; Ready)
    {
        Caption = 'Ready';
    }
    value(1; Missing)
    {
        Caption = 'Missing';
    }
    value(2; "Already Received")
    {
        Caption = 'Already Received';
    }
}
