namespace MsdsDispatch.Documents;

page 50520 "MSDS Item SDS"
{
    Caption = 'Safety Data Sheets of Item';
    PageType = List;
    ApplicationArea = All;
    SourceTable = "MSDS Item SDS";
    InsertAllowed = false;
    DataCaptionFields = "Item No.";

    layout
    {
        area(Content)
        {
            repeater(Sheets)
            {
                field("SDS No."; Rec."SDS No.")
                {
                    Editable = false;
                    ToolTip = 'Specifies a Safety Data Sheet that the item needs. An item can need more than one. Adding one does not send anything to customers who bought the item before.';
                }
                field("SDS Name"; Rec."SDS Name")
                {
                    ToolTip = 'Specifies the name of the Safety Data Sheet.';
                }
                field("Active Versions"; Rec."Active Versions")
                {
                    ToolTip = 'Specifies how many active versions the Safety Data Sheet has, one for each language.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(NewSDS)
            {
                Caption = 'New SDS';
                Image = New;
                Enabled = LockedItemNo <> '';
                ToolTip = 'Creates a Safety Data Sheet for this item from a PDF. The number and the name are filled in.';

                trigger OnAction()
                var
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    MSDSDocumentMgt.AddNewSDSForItem(LockedItemNo);
                    CurrPage.Update(false);
                end;
            }
            action(LinkSDS)
            {
                Caption = 'Add Existing SDS';
                Image = LinkWithExisting;
                Enabled = LockedItemNo <> '';
                ToolTip = 'Links Safety Data Sheets that you select from the list to this item. It does not send anything to customers who bought the item before.';

                trigger OnAction()
                var
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    MSDSDocumentMgt.LinkExistingSDS(LockedItemNo);
                    CurrPage.Update(false);
                end;
            }
            action(AddFile)
            {
                Caption = 'Add File';
                Image = Import;
                Enabled = Rec."SDS No." <> '';
                ToolTip = 'Adds a PDF to the selected Safety Data Sheet as a new version, for example in another language.';

                trigger OnAction()
                var
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    MSDSDocumentMgt.AddFile(Rec."SDS No.", '');
                    CurrPage.Update(false);
                end;
            }
        }
        area(Navigation)
        {
            action(OpenSDS)
            {
                Caption = 'Open SDS';
                Image = Document;
                RunObject = page "MSDS SDS Card";
                RunPageLink = "No." = field("SDS No.");
                Enabled = Rec."SDS No." <> '';
                ToolTip = 'Opens the Safety Data Sheet with its versions and items.';
            }
        }
        area(Promoted)
        {
            actionref(NewSDS_Promoted; NewSDS)
            {
            }
            actionref(LinkSDS_Promoted; LinkSDS)
            {
            }
            actionref(AddFile_Promoted; AddFile)
            {
            }
            actionref(OpenSDS_Promoted; OpenSDS)
            {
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

    /// <summary>
    /// Shows only the Safety Data Sheets of the item and links new ones to it. Call before the page is run.
    /// </summary>
    procedure SetItemNo(ItemNo: Code[20])
    begin
        LockedItemNo := ItemNo;
    end;
}
