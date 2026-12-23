namespace MsdsDispatch.Documents;

using Microsoft.Inventory.Item;
using MsdsDispatch.Dispatch;

pageextension 50537 "MSDS Item Card Ext" extends "Item Card"
{
    layout
    {
        addlast(Item)
        {
            group(MSDS)
            {
                Caption = 'MSDS';

                field("MSDS Required"; Rec."MSDS Required")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies whether an MSDS document is required for this item.';
                }
                field("MSDS Active Documents"; Rec."MSDS Active Documents")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies how many active MSDS documents the item has.';
                }
            }
        }
    }

    actions
    {
        addlast(Navigation)
        {
            action("MSDS Documents")
            {
                ApplicationArea = All;
                Caption = 'MSDS Documents';
                Image = Document;
                ToolTip = 'Opens the MSDS Document List filtered by the current item.';

                trigger OnAction()
                var
                    MSDSDocumentList: Page "MSDS Document List";
                begin
                    MSDSDocumentList.SetItemNo(Rec."No.");
                    MSDSDocumentList.Run();
                end;
            }
            action("MSDS Dispatches")
            {
                ApplicationArea = All;
                Caption = 'MSDS Dispatches';
                Image = SendMail;
                ToolTip = 'Opens the MSDS dispatches that include the current item.';

                trigger OnAction()
                var
                    MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
                begin
                    MSDSDispatchMgt.ShowItemDispatches(Rec."No.");
                end;
            }
        }
    }
}
