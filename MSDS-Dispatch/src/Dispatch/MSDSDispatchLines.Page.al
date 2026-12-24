namespace MsdsDispatch.Dispatch;

page 50534 "MSDS Dispatch Lines"
{
    Caption = 'MSDS Dispatch Lines';
    PageType = ListPart;
    SourceTable = "MSDS Dispatch Line";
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
                field("MSDS Document Entry No."; Rec."MSDS Document Entry No.")
                {
                    ToolTip = 'Specifies the linked MSDS document entry number (0 if missing).';
                }
                field("Version No."; Rec."Version No.")
                {
                    ToolTip = 'Specifies the MSDS version number.';
                }
                field("Replaced Version No."; Rec."Replaced Version No.")
                {
                    ToolTip = 'Specifies the MSDS version that an update replaces. It is empty when the update is the first version in this language.';
                }
                field("File Name"; Rec."File Name")
                {
                    ToolTip = 'Specifies the MSDS file name.';
                }
                field("Line Status"; Rec."Line Status")
                {
                    StyleExpr = StatusStyle;
                    ToolTip = 'Specifies the status of this dispatch line.';
                }
            }
        }
    }

    var
        StatusStyle: Text;

    trigger OnAfterGetRecord()
    begin
        case Rec."Line Status" of
            Rec."Line Status"::Missing:
                StatusStyle := Format(PageStyle::Unfavorable);
            Rec."Line Status"::"Already Received":
                StatusStyle := Format(PageStyle::Subordinate);
            else
                StatusStyle := Format(PageStyle::Standard);
        end;
    end;
}
