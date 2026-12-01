namespace SdsDelivery.Delivery;

using Microsoft.Sales.Customer;

pageextension 50536 "SDS Customer Card Ext" extends "Customer Card"
{
    layout
    {
        addafter("Language Code")
        {
            field("SDS Delivery Enabled"; Rec."SDS Delivery Enabled")
            {
                ApplicationArea = All;
                Caption = 'SDS Dispatch Enabled';
                ToolTip = 'Specifies whether SDS dispatch is enabled for the customer.';
            }
            field("SDS Recipient Email"; Rec."SDS Recipient Email")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies the email address of the SDS recipient.';
            }
        }

    }
}
