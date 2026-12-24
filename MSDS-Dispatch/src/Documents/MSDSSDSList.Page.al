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
                field(LanguagesField; Languages)
                {
                    Caption = 'Languages';
                    ToolTip = 'Specifies the languages that have an active version.';
                }
                field(StatusField; StatusText)
                {
                    Caption = 'Status';
                    StyleExpr = StatusStyle;
                    ToolTip = 'Specifies Expired when a version in any language has expired. Otherwise it specifies whether there is an active version, only a draft, or no version.';
                }
                field("Draft Versions"; Rec."Draft Versions")
                {
                    BlankZero = true;
                    ToolTip = 'Specifies how many versions wait for activation.';
                }
                field("Item Count"; Rec."Item Count")
                {
                    ToolTip = 'Specifies how many items use this Safety Data Sheet.';
                }
            }
        }
    }

    views
    {
        view(WithDrafts)
        {
            Caption = 'With Drafts';
            Filters = where("Draft Versions" = filter(> 0));
        }
        view(WithExpiredVersions)
        {
            Caption = 'Expired';
            Filters = where("Expired Versions" = filter(> 0));
        }
        view(WithoutActiveVersion)
        {
            Caption = 'Without Active Version';
            Filters = where("Active Versions" = const(0));
        }
        view(WithoutItems)
        {
            Caption = 'Without Items';
            Filters = where("Item Count" = const(0));
        }
    }

    var
        Languages: Text;
        StatusStyle: Text;
        StatusText: Text;
        NoVersionsLbl: Label 'No Versions', Comment = 'Status of a Safety Data Sheet that has no active, expired or draft version';

    trigger OnAfterGetRecord()
    begin
        Rec.CalcFields("Active Versions", "Draft Versions", "Expired Versions");
        Languages := '';
        if Rec."Active Versions" > 0 then
            Languages := Rec.GetActiveLanguages();
        SetStatus();
    end;

    local procedure SetStatus()
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        case true of
            Rec."Expired Versions" > 0:
                SDSVersion.Status := SDSVersion.Status::Expired;
            Rec."Active Versions" > 0:
                SDSVersion.Status := SDSVersion.Status::Active;
            Rec."Draft Versions" > 0:
                SDSVersion.Status := SDSVersion.Status::Draft;
            else begin
                StatusText := NoVersionsLbl;
                StatusStyle := 'Subordinate';
                exit;
            end;
        end;
        StatusText := Format(SDSVersion.Status);
        StatusStyle := SDSVersion.GetStatusStyle();
    end;

    procedure GetSelectedSDS(var SDS: Record "MSDS SDS")
    begin
        CurrPage.SetSelectionFilter(SDS);
    end;
}
