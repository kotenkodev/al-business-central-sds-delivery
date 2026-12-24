namespace MsdsDispatch.Documents;

using MsdsDispatch.Dispatch;

page 50530 "MSDS Document List"
{
    Caption = 'MSDS Document List';
    PageType = List;
    CardPageID = "MSDS Document Card";
    UsageCategory = Lists;
    ApplicationArea = All;
    SourceTable = "MSDS Document";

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
                    Editable = LockedItemNo = '';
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
                field("Item Description"; Rec."Item Description")
                {
                    ToolTip = 'Specifies the item description.';
                    Visible = false;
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
                    SelectedDocument: Record "MSDS Document";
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
        LockedItemNo: Code[20];
        StatusStyle: Text;

    trigger OnOpenPage()
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        if LockedItemNo <> '' then
            MSDSDocumentMgt.SetLockedItemFilter(Rec, LockedItemNo);

        // Superseded versions are on the card of the current document. The user can clear the filter to see all.
        if Rec.GetFilter(Status) = '' then
            Rec.SetFilter(Status, '<>%1', Rec.Status::Superseded);
    end;

    trigger OnAfterGetRecord()
    begin
        case Rec.Status of
            Rec.Status::Active:
                StatusStyle := Format(PageStyle::Favorable);
            Rec.Status::Expired:
                StatusStyle := Format(PageStyle::Unfavorable);
            Rec.Status::Superseded:
                StatusStyle := Format(PageStyle::Subordinate);
            else
                StatusStyle := Format(PageStyle::Standard);
        end;
    end;

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        if LockedItemNo <> '' then
            Rec.Validate("Item No.", LockedItemNo);
    end;

    /// <summary>
    /// Shows only the documents of the item and fixes the item of new documents. Call before the page is run.
    /// </summary>
    procedure SetItemNo(ItemNo: Code[20])
    begin
        LockedItemNo := ItemNo;
    end;

    procedure GetSelectedDocuments(var SelectedDocument: Record "MSDS Document")
    begin
        CurrPage.SetSelectionFilter(SelectedDocument);
    end;
}
