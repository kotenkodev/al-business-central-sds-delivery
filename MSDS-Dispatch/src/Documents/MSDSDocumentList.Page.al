namespace MsdsDispatch.Documents;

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
                ToolTip = 'Activates this MSDS document and supersedes any previous active version.';
                Enabled = Rec.Status <> Rec.Status::Active;
                trigger OnAction()
                var
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    MSDSDocumentMgt.ActivateWithConfirmation(Rec);
                    CurrPage.Update(false);
                end;
            }
        }
    }

    var
        LockedItemNo: Code[20];

    trigger OnOpenPage()
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        if LockedItemNo <> '' then
            MSDSDocumentMgt.SetLockedItemFilter(Rec, LockedItemNo);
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
}
