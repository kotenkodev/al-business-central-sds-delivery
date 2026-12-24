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

    actions
    {
        addlast(Processing)
        {
            action("MSDS Send")
            {
                Caption = 'Send MSDS';
                ApplicationArea = All;
                Image = SendMail;
                ToolTip = 'Sends MSDS documents that you choose to this customer now, also documents that the customer already has.';

                trigger OnAction()
                var
                    MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
                begin
                    MSDSDispatchMgt.SendToCustomer(Rec."No.");
                end;
            }
        }
        addlast(Category_Process)
        {
            actionref("MSDS Send_Promoted"; "MSDS Send")
            {
            }
        }
    }
}
