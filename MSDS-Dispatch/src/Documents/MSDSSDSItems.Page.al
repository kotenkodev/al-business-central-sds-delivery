namespace MsdsDispatch.Documents;

page 50519 "MSDS SDS Items"
{
    Caption = 'Items';
    PageType = ListPart;
    ApplicationArea = All;
    SourceTable = "MSDS Item SDS";
    DelayedInsert = true;

    layout
    {
        area(Content)
        {
            repeater(Items)
            {
                field("Item No."; Rec."Item No.")
                {
                    ToolTip = 'Specifies an item that uses this Safety Data Sheet. Adding an item does not send anything to customers who bought it before.';
                }
                field("Item Description"; Rec."Item Description")
                {
                    ToolTip = 'Specifies the description of the item.';
                }
            }
        }
    }
}
