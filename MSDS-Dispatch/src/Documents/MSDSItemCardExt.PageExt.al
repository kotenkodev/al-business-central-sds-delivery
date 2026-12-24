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
                    ToolTip = 'Specifies whether customers who buy this item must get a Safety Data Sheet.';
                }
                field("MSDS SDS Count"; Rec."MSDS SDS Count")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies how many Safety Data Sheets are linked to the item.';

                    trigger OnDrillDown()
                    begin
                        ShowSafetyDataSheets();
                    end;
                }
            }
        }
    }

    actions
    {
        addlast(Navigation)
        {
            action("MSDS Safety Data Sheets")
            {
                ApplicationArea = All;
                Caption = 'Safety Data Sheets';
                Image = Document;
                ToolTip = 'Shows the Safety Data Sheets of this item. You can link another one or create a new one.';

                trigger OnAction()
                begin
                    ShowSafetyDataSheets();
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

    local procedure ShowSafetyDataSheets()
    var
        MSDSItemSDS: Page "MSDS Item SDS";
    begin
        MSDSItemSDS.SetItemNo(Rec."No.");
        MSDSItemSDS.RunModal();
        CurrPage.Update(false);
    end;
}
