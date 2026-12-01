namespace SdsDelivery.Setup;

page 50535 "SDS Setup Card"
{
    Caption = 'SDS Setup Card';
    PageType = Card;
    SourceTable = "SDS Setup";
    ApplicationArea = All;
    UsageCategory = Administration;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(content)
        {
            group(General)
            {
                Caption = 'General';
                field(Enabled; Rec.Enabled)
                {
                    ToolTip = 'Specifies whether SDS delivery is enabled.';
                }
                field("Default Language Code"; Rec."Default Language Code")
                {
                    ToolTip = 'Specifies the fallback language when the customer language has no SDS.';
                }
                field("Warning Days"; Rec."Warning Days")
                {
                    ToolTip = 'Specifies how many days before Valid Until a warning is shown.';
                }
                field("Max Retries"; Rec."Max Retries"
                 )
                {
                    ToolTip = 'Specifies the maximum number of times to retry an SDS delivery.';

                }
                field("Storage Type"; Rec."Storage Type")
                {
                    ToolTip = 'Specifies the storage type for SDS documents.';
                }
            }
            group(Delivery)
            {
                Caption = 'Dispatch';
                field("Block Posting Without SDS"; Rec."Block Posting Without SDS")
                {
                    ToolTip = 'Specifies whether posting is blocked if there is no SDS document for the customer.';
                }
                field("Max File Size (MB)"; Rec."Max File Size (MB)")
                {
                    ToolTip = 'Specifies the maximum file size in MB for SDS documents.';

                }
                field("Sender Type"; Rec."Sender Type")
                {
                    ToolTip = 'Specifies the sender type for SDS delivery.';

                }
            }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.GetSetup();
    end;

}
