namespace SdsDelivery.Delivery;

page 50533 "SDS Delivery Card"
{
    Caption = 'SDS Dispatch';
    PageType = Card;
    SourceTable = "SDS Delivery";
    ApplicationArea = All;
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';

                field("Entry No."; Rec."Entry No.")
                {
                    ToolTip = 'Specifies the delivery entry number.';
                }
                field("Created At"; Rec."Created At")
                {
                    ToolTip = 'Specifies when the delivery was created.';
                }
                field(Reason; Rec.Reason)
                {
                    ToolTip = 'Specifies why the delivery was created (Invoice or Update).';
                }
                field("Sales Invoice No."; Rec."Sales Invoice No.")
                {
                    ToolTip = 'Specifies the posted sales invoice number.';
                }
                field("Customer No."; Rec."Customer No.")
                {
                    ToolTip = 'Specifies the customer number.';
                }
                field("Recipient Email"; Rec."Recipient Email")
                {
                    ToolTip = 'Specifies the recipient email address.';
                }
                field("Language Code"; Rec."Language Code")
                {
                    ToolTip = 'Specifies the language code used to look up SDS documents.';
                }
                field("Line Count"; Rec."Line Count")
                {
                    ToolTip = 'Specifies the number of lines in this delivery.';
                }
                field("Next Retry At"; Rec."Next Retry At")
                {
                    ToolTip = 'Specifies when the next retry attempt is scheduled.';
                }
            }
            group(Processing)
            {
                Caption = 'Processing';

                field(Status; Rec.Status)
                {
                    ToolTip = 'Specifies the current delivery status.';
                }
                field("Retry Count"; Rec."Retry Count")
                {
                    ToolTip = 'Specifies how many send attempts have been made.';
                }
                field("Sent At"; Rec."Sent At")
                {
                    ToolTip = 'Specifies when the delivery was sent.';
                }
                field("Error Text"; Rec."Error Text")
                {
                    ToolTip = 'Specifies the last error message if delivery failed.';
                }
                field("Trigger Document Entry No."; Rec."Trigger Document Entry No.")
                {
                    ToolTip = 'Specifies the SDS document that triggered an Update delivery.';
                }
            }
            part(DeliveryLines; "SDS Delivery Lines")
            {
                ApplicationArea = All;
                SubPageLink = "Delivery Entry No." = field("Entry No.");
            }
        }
    }
}
