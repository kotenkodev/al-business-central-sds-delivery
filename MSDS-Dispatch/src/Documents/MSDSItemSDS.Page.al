namespace MsdsDispatch.Documents;

page 50520 "MSDS Item SDS"
{
    Caption = 'Safety Data Sheets of Item';
    PageType = List;
    ApplicationArea = All;
    SourceTable = "MSDS Item SDS";
    DelayedInsert = true;
    DataCaptionFields = "Item No.";

    layout
    {
        area(Content)
        {
            repeater(Sheets)
            {
                field("SDS No."; Rec."SDS No.")
                {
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
                Caption = 'New SDS for Item';
                Image = New;
                Enabled = LockedItemNo <> '';
                ToolTip = 'Creates a Safety Data Sheet with the next number and the name of this item, links it to the item and opens it.';

                trigger OnAction()
                var
                    SDS: Record "MSDS SDS";
                    MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
                begin
                    SDS.Get(MSDSDocumentMgt.CreateSDSForItem(LockedItemNo));
                    CurrPage.Update(false);
                    Page.Run(Page::"MSDS SDS Card", SDS);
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

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        if LockedItemNo <> '' then
            Rec."Item No." := LockedItemNo;
    end;

    /// <summary>
    /// Shows only the Safety Data Sheets of the item and links new ones to it. Call before the page is run.
    /// </summary>
    procedure SetItemNo(ItemNo: Code[20])
    begin
        LockedItemNo := ItemNo;
    end;
}
