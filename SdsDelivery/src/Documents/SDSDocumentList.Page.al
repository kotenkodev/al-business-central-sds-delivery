namespace SdsDelivery.Documents;

page 50530 "SDS Document List"
{
    Caption = 'SDS Document List';
    PageType = List;
    CardPageID = "SDS Document Card";
    UsageCategory = Lists;
    ApplicationArea = All;
    SourceTable = "SDS Document";

    layout
    {
        area(content)
        {
            repeater(Group)
            {
                field("Entry No."; Rec."Entry No.")
                {
                    ToolTip = 'Specifies the entry number.';
                }
                field("Item No."; Rec."Item No.")
                {
                    ToolTip = 'Specifies the item number.';
                }
                field("Item Description"; Rec."Item Description")
                {
                    ToolTip = 'Specifies the item description.';
                }
                field("Revision Date"; Rec."Revision Date")
                {
                    ToolTip = 'Specifies the revision date.';
                }
                field("Valid Until"; Rec."Valid Until")
                {
                    ToolTip = 'Specifies the internal review date.';
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Specifies the document status.';
                }
                field("File Name"; Rec."File Name")
                {
                    ToolTip = 'Specifies the name of the uploaded file.';
                }
                field("Language Code"; Rec."Language Code")
                {
                    ToolTip = 'Specifies the language code.';
                }
                field("Version No."; Rec."Version No.")
                {
                    ToolTip = 'Specifies the version number.';
                }
            }
        }
    }
    actions
    {
        area(Processing)
        {
            action(Activate)
            {
                ApplicationArea = All;
                Caption = 'Activate';
                Image = Approve;
                ToolTip = 'Activates this SDS document and supersedes any previous active version.';
                Enabled = Rec.Status <> Rec.Status::Active;
                trigger OnAction()
                var
                    SDSDocumentMgt: Codeunit "SDS Document Mgt";
                begin
                    SDSDocumentMgt.Activate(Rec);
                    CurrPage.Update(false);
                end;
            }
        }
    }
}
