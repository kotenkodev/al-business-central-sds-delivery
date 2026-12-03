namespace SdsDelivery.Documents;

page 50531 "SDS Document Card"
{
    Caption = 'SDS Document';
    PageType = Card;
    ApplicationArea = All;
    SourceTable = "SDS Document";

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field("Entry No."; Rec."Entry No.")
                {
                    ToolTip = 'Specifies the entry number.';
                    Editable = false;
                }
                field("Item No."; Rec."Item No.")
                {
                    ToolTip = 'Specifies the item the SDS belongs to.';
                    Editable = Rec.Status = Rec.Status::Draft;
                    ShowMandatory = true;
                }
                field("Item Description"; Rec."Item Description")
                {
                    ToolTip = 'Specifies the item description.';
                }
                field("Language Code"; Rec."Language Code")
                {
                    ToolTip = 'Specifies the language of the SDS.';
                    Editable = Rec.Status = Rec.Status::Draft;
                    ShowMandatory = true;
                }
                field("Version No."; Rec."Version No.")
                {
                    ToolTip = 'Specifies the version of the SDS.';
                    Editable = Rec.Status = Rec.Status::Draft;
                    ShowMandatory = true;
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Specifies the document status.';
                }
                field("File Name"; Rec."File Name")
                {
                    ToolTip = 'Specifies the name of the uploaded file.';
                    Editable = false;
                }
                field("Storage Type"; Rec."Storage Type")
                {
                    ToolTip = 'Specifies where the SDS file is stored.';
                    Editable = false;
                }
            }
            group(Validity)
            {
                Caption = 'Validity';

                field("Revision Date"; Rec."Revision Date")
                {
                    ToolTip = 'Specifies the date of the SDS revision.';
                }
                field("Valid Until"; Rec."Valid Until")
                {
                    ToolTip = 'Specifies the internal review date of the SDS.';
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
            action(UploadPDF)
            {
                ApplicationArea = All;
                Caption = 'Upload PDF';
                Image = Import;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Uploads a PDF file for this SDS document.';
                Enabled = Rec.Status = Rec.Status::Draft;

                trigger OnAction()
                var
                    SDSDocumentMgt: Codeunit "SDS Document Mgt";
                begin
                    SDSDocumentMgt.UploadFile(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(DownloadPDF)
            {
                ApplicationArea = All;
                Caption = 'Download PDF';
                Image = ExportFile;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Downloads the stored PDF file for this SDS document.';

                trigger OnAction()
                var
                    SDSDocumentMgt: Codeunit "SDS Document Mgt";
                begin
                    SDSDocumentMgt.DownloadFile(Rec);
                end;
            }

            action(PreviewPDF)
            {
                ApplicationArea = All;
                Caption = 'Preview PDF';
                Image = View;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Opens the SDS PDF directly in the browser without downloading.';
                trigger OnAction()
                var
                    SDSDocumentMgt: Codeunit "SDS Document Mgt";
                begin
                    SDSDocumentMgt.PreviewFile(Rec);
                end;
            }
        }
    }
    trigger OnAfterGetCurrRecord()
    begin
        CurrPage.Editable := Rec.Status <> Rec.Status::Superseded;
    end;
}
