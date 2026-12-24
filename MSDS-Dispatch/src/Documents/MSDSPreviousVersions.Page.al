namespace MsdsDispatch.Documents;

page 50545 "MSDS Previous Versions"
{
    Caption = 'Previous Versions';
    PageType = ListPart;
    CardPageId = "MSDS Document Card";
    ApplicationArea = All;
    SourceTable = "MSDS Document";
    SourceTableView = sorting("Entry No.") order(descending) where(Status = const(Superseded));
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Versions)
            {
                field("Version No."; Rec."Version No.")
                {
                    ToolTip = 'Specifies the version number.';
                }
                field("Revision Date"; Rec."Revision Date")
                {
                    ToolTip = 'Specifies the revision date.';
                }
                field("File Name"; Rec."File Name")
                {
                    ToolTip = 'Specifies the name of the uploaded file.';
                }
                field("Created By"; Rec."Created By")
                {
                    ToolTip = 'Specifies the user who created the document.';
                }
                field("Created At"; Rec.SystemCreatedAt)
                {
                    Caption = 'Created At';
                    ToolTip = 'Specifies when the document was created.';
                }
                field("Activated By"; Rec."Activated By")
                {
                    ToolTip = 'Specifies the user who activated the document. Activation sends a new version to customers.';
                }
                field("Activated At"; Rec."Activated At")
                {
                    ToolTip = 'Specifies when the document was activated.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(PreviewPDF)
            {
                Caption = 'Preview PDF';
                Image = View;
                ToolTip = 'Opens the MSDS PDF directly in the browser without downloading.';

                trigger OnAction()
                var
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    MSDSDocumentMgt.PreviewFile(Rec);
                end;
            }
        }
    }
}
