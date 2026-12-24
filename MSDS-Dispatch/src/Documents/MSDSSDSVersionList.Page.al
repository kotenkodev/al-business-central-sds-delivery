namespace MsdsDispatch.Documents;

using MsdsDispatch.Dispatch;

page 50530 "MSDS SDS Version List"
{
    Caption = 'SDS Versions';
    PageType = List;
    CardPageID = "MSDS SDS Version Card";
    UsageCategory = Lists;
    ApplicationArea = All;
    SourceTable = "MSDS SDS Version";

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
                field("SDS No."; Rec."SDS No.")
                {
                    ToolTip = 'Specifies the Safety Data Sheet that this version belongs to.';
                    Editable = LockedSDSNo = '';
                }
                field("SDS Name"; Rec."SDS Name")
                {
                    ToolTip = 'Specifies the name of the Safety Data Sheet.';
                }
                field("Language Code"; Rec."Language Code")
                {
                    ToolTip = 'Specifies the language code.';
                }
                field("Version No."; Rec."Version No.")
                {
                    ToolTip = 'Specifies the version number.';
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
        }
    }

    views
    {
        view(DraftDocuments)
        {
            Caption = 'Drafts';
            Filters = where(Status = const(Draft));
        }
        view(ActiveDocuments)
        {
            Caption = 'Active';
            Filters = where(Status = const(Active));
        }
        view(ExpiredDocuments)
        {
            Caption = 'Expired';
            Filters = where(Status = const(Expired));
        }
    }

    var
        LockedSDSNo: Code[20];
        StatusStyle: Text;

    trigger OnOpenPage()
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        if LockedSDSNo <> '' then
            MSDSDocumentMgt.SetLockedSDSFilter(Rec, LockedSDSNo);

        // Superseded versions are on the card of the current document. The user can clear the filter to see all.
        if Rec.GetFilter(Status) = '' then
            Rec.SetFilter(Status, '<>%1', Rec.Status::Superseded);
    end;

    trigger OnAfterGetRecord()
    begin
        StatusStyle := Rec.GetStatusStyle();
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        if LockedSDSNo <> '' then
            Rec.Validate("SDS No.", LockedSDSNo);
    end;

    /// <summary>
    /// Shows only the versions of the SDS and fixes the SDS of new versions. Call before the page is run.
    /// </summary>
    procedure SetSDSNo(SDSNo: Code[20])
    begin
        LockedSDSNo := SDSNo;
    end;

    procedure GetSelectedDocuments(var SelectedDocument: Record "MSDS SDS Version")
    begin
        CurrPage.SetSelectionFilter(SelectedDocument);
    end;
}
