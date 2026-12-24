namespace MsdsDispatch.Dispatch;

enum 50508 "MSDS Dispatch Reason"
{
    value(0; Invoice)
    {
        Caption = 'Invoice';
    }
    value(1; Update)
    {
        Caption = 'Update';
    }
    value(2; Manual)
    {
        Caption = 'Manual';
    }
}
