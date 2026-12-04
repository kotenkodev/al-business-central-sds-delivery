namespace SdsDelivery.Delivery;

page 50532 "SDS Delivery List"
{
    Caption = 'SDS Dispatches';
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
    actions
    {
        area(Processing)
        {
            action(ProcessNow)
            {
                Caption = 'Process Now';
                ApplicationArea = All;
                Image = Process;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Processes all queued dispatches.';

                trigger OnAction()
                var
                    DeliveryProcessor: Codeunit "SDS Delivery Processor";
                begin
                    DeliveryProcessor.ProcessAllNow();
                    CurrPage.Update(false);
                end;
            }
            action(Retry)
            {
                Caption = 'Retry';
                ApplicationArea = All;
                Image = Refresh;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Re-checks missing SDS documents and recipient email, returning the failed dispatch to Queued if resolved.';

                trigger OnAction()
                var
                    SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
                begin
                    SDSDeliveryMgt.RetryDelivery(Rec);
                    CurrPage.Update(false);
                end;
            }
            action(Audit)
            {
                Caption = 'Audit';
                ApplicationArea = All;
                Image = Report;
                Promoted = true;
                PromotedCategory = Report;
                ToolTip = 'Shows the audit report for this dispatch.';

                trigger OnAction()
                var
                    SDSDelivery: Record "SDS Delivery";
                begin
                    CurrPage.SetSelectionFilter(SDSDelivery);
                    Report.RunModal(Report::"SDS Delivery Audit", true, false, SDSDelivery);
                end;
            }
        }
    }
}
