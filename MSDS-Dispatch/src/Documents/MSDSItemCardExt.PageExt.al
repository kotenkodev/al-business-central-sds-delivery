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

                    trigger OnValidate()
                    begin
                        UpdateSDSState();
                    end;
                }
                field("MSDS SDS State"; SDSState)
                {
                    ApplicationArea = All;
                    Caption = 'Safety Data Sheets';
                    Editable = false;
                    StyleExpr = SDSStateStyle;
                    ToolTip = 'Specifies the languages in which all Safety Data Sheets of the item have an active version, or what is missing. Choose the text to see or add Safety Data Sheets.';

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

    var
        SDSState: Text;
        SDSStateStyle: Text;
        NotRequiredLbl: Label 'Not required', Comment = 'Text on the item card when the item does not need a Safety Data Sheet';

    trigger OnAfterGetCurrRecord()
    begin
        UpdateSDSState();
    end;

    local procedure UpdateSDSState()
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        IsReady: Boolean;
    begin
        SDSStateStyle := Format(PageStyle::Standard);
        SDSState := NotRequiredLbl;
        if not Rec."MSDS Required" then
            exit;

        SDSState := MSDSDocumentMgt.GetItemSDSState(Rec."No.", IsReady);
        if IsReady then
            SDSStateStyle := Format(PageStyle::Favorable)
        else
            SDSStateStyle := Format(PageStyle::Unfavorable);
    end;

    local procedure ShowSafetyDataSheets()
    var
        MSDSItemSDS: Page "MSDS Item SDS";
    begin
        MSDSItemSDS.SetItemNo(Rec."No.");
        MSDSItemSDS.RunModal();
        UpdateSDSState();
    end;
}
