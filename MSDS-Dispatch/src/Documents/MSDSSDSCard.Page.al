namespace MsdsDispatch.Documents;

page 50517 "MSDS SDS Card"
{
    Caption = 'Safety Data Sheet';
    PageType = Card;
    ApplicationArea = All;
    SourceTable = "MSDS SDS";

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field("No."; Rec."No.")
                {
                    ToolTip = 'Specifies the number of the Safety Data Sheet. Leave it empty to get the next number.';
                }
                field(Name; Rec.Name)
                {
                    ToolTip = 'Specifies the name of the product or product group that the Safety Data Sheet describes.';
                    ShowMandatory = true;
                }
            }
            part(Versions; "MSDS SDS Versions")
            {
                Caption = 'Versions';
                SubPageLink = "SDS No." = field("No.");
            }
            part(Items; "MSDS SDS Items")
            {
                Caption = 'Items';
                SubPageLink = "SDS No." = field("No.");
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(AddFile)
            {
                Caption = 'Add File';
                Image = Import;
                Enabled = Rec."No." <> '';
                ToolTip = 'Adds a PDF to this Safety Data Sheet as a new version.';

                trigger OnAction()
                var
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    MSDSDocumentMgt.AddFile(Rec."No.", '');
                    CurrPage.Update(false);
                end;
            }
            action(ShowHistory)
            {
                Caption = 'Show History';
                Image = History;
                Visible = not IsHistoryShown;
                ToolTip = 'Shows also the versions that were replaced by newer ones.';

                trigger OnAction()
                begin
                    SetHistoryShown(true);
                end;
            }
            action(HideHistory)
            {
                Caption = 'Hide History';
                Image = History;
                Visible = IsHistoryShown;
                ToolTip = 'Hides the versions that were replaced by newer ones.';

                trigger OnAction()
                begin
                    SetHistoryShown(false);
                end;
            }
        }
        area(Promoted)
        {
            actionref(AddFile_Promoted; AddFile)
            {
            }
            actionref(ShowHistory_Promoted; ShowHistory)
            {
            }
            actionref(HideHistory_Promoted; HideHistory)
            {
            }
        }
    }

    var
        IsHistoryShown: Boolean;

    trigger OnOpenPage()
    begin
        SetHistoryShown(false);
    end;

    local procedure SetHistoryShown(IsShown: Boolean)
    begin
        IsHistoryShown := IsShown;
        CurrPage.Versions.Page.ShowSuperseded(IsShown);
    end;
}
