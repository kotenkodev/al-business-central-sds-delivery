namespace SdsDelivery.Documents;

using Microsoft.Inventory.Item;

pageextension 50537 "SDS Item Card Ext" extends "Item Card"
{
    layout
    {
        addlast(Item)
        {
            group(SDS)
            {
                Caption = 'SDS';

                field("SDS Required"; Rec."SDS Required")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies whether an SDS document is required for this item.';
                }
                field("SDS Active Documents"; Rec."SDS Active Documents")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies how many active SDS documents the item has.';
                }
            }
        }
    }

    actions
    {
        addlast(Navigation)
        {
            action("SDS Documents")
            {
                ApplicationArea = All;
                Caption = 'SDS Documents';
                Image = Document;
                ToolTip = 'Opens the SDS Document List filtered by the current item.';
                RunObject = page "SDS Document List";
                RunPageLink = "Item No." = field("No.");
            }
        }
    }
}
