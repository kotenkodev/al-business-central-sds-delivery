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
                ToolTip = 'Specifies whether MSDS dispatch is enabled for the customer.';
            }
            field("MSDS Recipient Email"; Rec."MSDS Recipient Email")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies the email address of the MSDS recipient.';
            }
        }
    }
}
