namespace MsdsDispatch.Documents;

using MsdsDispatch.Dispatch;

page 50545 "MSDS SDS Versions"
{
    Caption = 'SDS Versions';
    PageType = ListPart;
    ApplicationArea = All;
    SourceTable = "MSDS SDS Version";
    SourceTableView = sorting("Entry No.") order(descending);
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Versions)
            {
                field("Language Code"; Rec."Language Code")
                {
                    ToolTip = 'Specifies the language code.';
                }
                field("Version No."; Rec."Version No.")
                {
                    ToolTip = 'Specifies the version number.';

                    trigger OnDrillDown()
                    begin
                        Page.Run(Page::"MSDS SDS Version Card", Rec);
                    end;
                }
                field(Status; Rec.Status)
                {
                    StyleExpr = StatusStyle;
                    ToolTip = 'Specifies the document status.';
                }
                field("Revision Date"; Rec."Revision Date")
                {
                    ToolTip = 'Specifies the revision date.';
                }
                field("Valid Until"; Rec."Valid Until")
                {
                    ToolTip = 'Specifies the internal review date.';
                }
                field("File Name"; Rec."File Name")
                {
                    ToolTip = 'Specifies the name of the uploaded file. Choose it to open the PDF.';

                    trigger OnDrillDown()
                    var
                        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                    begin
                        MSDSDocumentMgt.PreviewFile(Rec);
                    end;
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
            action(Activate)
            {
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
            action(NewVersion)
            {
                Caption = 'New Version';
                Image = Import;
                ToolTip = 'Adds a PDF in the language of the selected version. When it is activated, it replaces the active version.';
                Enabled = (Rec."Entry No." <> 0) and (Rec.Status <> Rec.Status::Superseded);

                trigger OnAction()
                var
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    MSDSDocumentMgt.AddFile(Rec."SDS No.", Rec."Language Code");
                    CurrPage.Update(false);
                end;
            }
            action(SendToCustomer)
            {
                Caption = 'Send to Customer';
                Image = SendMail;
                ToolTip = 'Sends the selected active MSDS documents now, in one email, to a customer that you choose.';
                Enabled = Rec.Status = Rec.Status::Active;

                trigger OnAction()
                var
                    SelectedDocument: Record "MSDS SDS Version";
                    MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
                begin
                    CurrPage.SetSelectionFilter(SelectedDocument);
                    MSDSDispatchMgt.SendDocuments(SelectedDocument);
                end;
            }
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

    var
        IsSupersededHidden: Boolean;
        StatusStyle: Text;

    trigger OnOpenPage()
    begin
        // The card can call ShowSuperseded before this part opens, and opening resets the filters.
        if IsSupersededHidden then
            SetStatusFilter();
    end;

    trigger OnAfterGetRecord()
    begin
        StatusStyle := Rec.GetStatusStyle();
    end;

    procedure ShowSuperseded(IsShown: Boolean)
    begin
        IsSupersededHidden := not IsShown;
        SetStatusFilter();
        CurrPage.Update(false);
    end;

    local procedure SetStatusFilter()
    begin
        if IsSupersededHidden then
            Rec.SetFilter(Status, '<>%1', Rec.Status::Superseded)
        else
            Rec.SetRange(Status);
    end;
}
