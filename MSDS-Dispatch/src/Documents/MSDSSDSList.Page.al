namespace MsdsDispatch.Documents;

page 50529 "MSDS SDS List"
{
    Caption = 'Safety Data Sheets';
    PageType = List;
    CardPageId = "MSDS SDS Card";
    UsageCategory = Lists;
    ApplicationArea = All;
    SourceTable = "MSDS SDS";
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Sheets)
            {
                field("No."; Rec."No.")
                {
                    ToolTip = 'Specifies the number of the Safety Data Sheet.';
                }
                field(Name; Rec.Name)
                {
                    ToolTip = 'Specifies the name of the product or product group that the Safety Data Sheet describes.';
                }
                field("Item Count"; Rec."Item Count")
                {
                    ToolTip = 'Specifies how many items use this Safety Data Sheet.';
                }
                field("Active Versions"; Rec."Active Versions")
                {
                    ToolTip = 'Specifies how many active versions the Safety Data Sheet has, one for each language.';
                }
            }
        }
    }

    procedure GetSelectedSDS(var SDS: Record "MSDS SDS")
    begin
        CurrPage.SetSelectionFilter(SDS);
    end;
}
