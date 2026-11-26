page 50532 "SDS Delivery List"
{
    Caption = 'SDS Delivery List';
    PageType = List;
    SourceTable = "SDS Delivery";
    CardPageId = "SDS Delivery Card";
    UsageCategory = Lists;
    ApplicationArea = All;
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Deliveries)
            {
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
                    ToolTip = 'Specifies why the delivery was created.';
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
                    ToolTip = 'Specifies the language code used for SDS lookup.';
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Specifies the current delivery status.';
                }
                field("Line Count"; Rec."Line Count")
                {
                    ToolTip = 'Specifies the number of lines in this delivery.';
                }
                field("Retry Count"; Rec."Retry Count")
                {
                    ToolTip = 'Specifies the number of send attempts.';
                }
                field("Sent At"; Rec."Sent At")
                {
                    ToolTip = 'Specifies when the delivery was sent.';
                }
                field("Error Text"; Rec."Error Text")
                {
                    ToolTip = 'Specifies the last error message if delivery failed.';
                }
            }
        }
    }
}
