namespace MsdsDispatch.Dispatch;

using Microsoft.Sales.History;

pageextension 50515 "MSDS Posted Sales Invs. Ext" extends "Posted Sales Invoices"
{
    actions
    {
        addlast(navigation)
        {
            action("MSDS Dispatches")
            {
                ApplicationArea = All;
                Caption = 'MSDS Dispatches';
                Image = SendMail;
                ToolTip = 'Opens the MSDS dispatches created for the posted sales invoice.';
                RunObject = page "MSDS Dispatch List";
                RunPageLink = "Sales Invoice No." = field("No.");
            }
        }
    }
}
