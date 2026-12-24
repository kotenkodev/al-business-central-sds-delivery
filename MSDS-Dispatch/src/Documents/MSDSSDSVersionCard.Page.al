namespace MsdsDispatch.Documents;

using MsdsDispatch.Dispatch;

page 50531 "MSDS SDS Version Card"
{
    Caption = 'SDS Version';
    PageType = Card;
    ApplicationArea = All;
    SourceTable = "MSDS SDS Version";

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
                field("SDS No."; Rec."SDS No.")
                {
                    ToolTip = 'Specifies the Safety Data Sheet that this version belongs to.';
                    Editable = (Rec.Status = Rec.Status::Draft) and (LockedSDSNo = '');
                    ShowMandatory = true;
                }
                field("SDS Name"; Rec."SDS Name")
                {
                    ToolTip = 'Specifies the name of the Safety Data Sheet.';
                }
                field("Language Code"; Rec."Language Code")
                {
                    ToolTip = 'Specifies the language of the MSDS.';
                    Editable = Rec.Status = Rec.Status::Draft;
                    ShowMandatory = true;
                }
                field("Version No."; Rec."Version No.")
                {
                    ToolTip = 'Specifies the version of the MSDS.';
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
                    ToolTip = 'Specifies where the MSDS file is stored.';
                    Editable = false;
                }
            }
            group(Validity)
            {
                Caption = 'Validity';

                field("Revision Date"; Rec."Revision Date")
                {
                    ToolTip = 'Specifies the date of the MSDS revision. It is required for activation.';
                    ShowMandatory = true;
                }
                field("Valid Until"; Rec."Valid Until")
                {
                    ToolTip = 'Specifies the internal review date of the MSDS.';
                }
            }
            group(History)
            {
                Caption = 'History';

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
            part(PreviousVersions; "MSDS SDS Versions")
            {
                Caption = 'Previous Versions';
                SubPageLink = "SDS No." = field("SDS No."), "Language Code" = field("Language Code"), Status = const(Superseded);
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
                ToolTip = 'Activates this MSDS document and supersedes any previous active version.';
                Enabled = (Rec.Status = Rec.Status::Draft) or (Rec.Status = Rec.Status::Expired);
                trigger OnAction()
                var
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    MSDSDocumentMgt.ActivateWithConfirmation(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(SendToCustomer)
            {
                ApplicationArea = All;
                Caption = 'Send to Customer';
                Image = SendMail;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Sends this active MSDS document now to a customer that you choose.';
                Enabled = Rec.Status = Rec.Status::Active;

                trigger OnAction()
                var
                    SelectedDocument: Record "MSDS SDS Version";
                    MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
                begin
                    SelectedDocument.SetRange("Entry No.", Rec."Entry No.");
                    MSDSDispatchMgt.SendDocuments(SelectedDocument);
                end;
            }
            action(UploadPDF)
            {
                ApplicationArea = All;
                Caption = 'Upload PDF';
                Image = Import;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Uploads a PDF file for this MSDS document.';
                Enabled = Rec.Status = Rec.Status::Draft;

                trigger OnAction()
                var
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    MSDSDocumentMgt.UploadFile(Rec);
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
                ToolTip = 'Downloads the stored PDF file for this MSDS document.';

                trigger OnAction()
                var
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    MSDSDocumentMgt.DownloadFile(Rec);
                end;
            }

            action(PreviewPDF)
            {
                ApplicationArea = All;
                Caption = 'Preview PDF';
                Image = View;
                Promoted = true;
                PromotedCategory = Process;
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
    var
        LockedSDSNo: Code[20];

    trigger OnOpenPage()
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        // Opened from a list that is fixed to one SDS.
        LockedSDSNo := MSDSDocumentMgt.GetLockedSDSNo(Rec);
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        if LockedSDSNo <> '' then
            Rec.Validate("SDS No.", LockedSDSNo);
    end;

    trigger OnAfterGetCurrRecord()
    begin
        CurrPage.Editable := Rec.Status <> Rec.Status::Superseded;
    end;
}
