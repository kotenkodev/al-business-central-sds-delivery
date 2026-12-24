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
            action(NewVersion)
            {
                Caption = 'New Version';
                Image = New;
                Enabled = Rec."No." <> '';
                ToolTip = 'Creates a draft version of this Safety Data Sheet and opens it, so that you can choose the language and upload the PDF.';

                trigger OnAction()
                var
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    MSDSDocumentMgt.OpenNewVersion(Rec."No.");
                end;
            }
        }
        area(Promoted)
        {
            actionref(NewVersion_Promoted; NewVersion)
            {
            }
        }
    }
}
