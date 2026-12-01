namespace SdsDelivery.Delivery;


page 50534 "SDS Delivery Lines"
{
    Caption = 'SDS Dispatch Lines';
    PageType = ListPart;
    SourceTable = "SDS Delivery Line";
    ApplicationArea = All;
    Editable = false;
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Line No."; Rec."Line No.")
                {
                    ToolTip = 'Specifies the line number.';
                }
                field("Item No."; Rec."Item No.")
                {
                    ToolTip = 'Specifies the item number.';
                }
                field("SDS Document Entry No."; Rec."SDS Document Entry No.")
                {
                    ToolTip = 'Specifies the linked SDS document entry number (0 if missing).';
                }
                field("Version No."; Rec."Version No.")
                {
                    ToolTip = 'Specifies the SDS version number.';
                }
                field("File Name"; Rec."File Name")
                {
                    ToolTip = 'Specifies the SDS file name.';
                }
                field("Line Status"; Rec."Line Status")
                {
                    ToolTip = 'Specifies the status of this delivery line.';
                }
            }
        }
    }
}
