namespace MsdsDispatch.Dispatch;

using Microsoft.Sales.Customer;

pageextension 50536 "MSDS Customer Card Ext" extends "Customer Card"
{
    layout
    {
        addafter("Language Code")
        {
            field("MSDS Dispatch Enabled"; Rec."MSDS Dispatch Enabled")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies whether MSDS documents are sent to the customer. They are sent to the email on the customer card.';
            }
        }
    }
}
