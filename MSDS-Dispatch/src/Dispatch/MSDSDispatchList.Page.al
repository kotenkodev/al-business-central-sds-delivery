namespace MsdsDispatch.Dispatch;

page 50532 "MSDS Dispatch List"
{
    Caption = 'MSDS Dispatches';
    PageType = List;
    SourceTable = "MSDS Dispatch";
    CardPageId = "MSDS Dispatch Card";
    UsageCategory = Lists;
    ApplicationArea = All;
    Editable = false;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            repeater(Dispatches)
            {
                field("Entry No."; Rec."Entry No.")
                {
                    ToolTip = 'Specifies the dispatch entry number.';
                }
                field("Created At"; Rec."Created At")
                {
                    ToolTip = 'Specifies when the dispatch was created.';
                }
                field(Reason; Rec.Reason)
                {
                    ToolTip = 'Specifies why the dispatch was created.';
                }
                field("Sales Invoice No."; Rec."Sales Invoice No.")
                {
                    ToolTip = 'Specifies the posted sales invoice number.';

                    trigger OnDrillDown()
                    var
                        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
                    begin
                        MSDSDispatchMgt.ShowSalesInvoice(Rec);
                    end;
                }
                field("Order No."; Rec."Order No.")
                {
                    ToolTip = 'Specifies the sales order that the invoice was posted from.';
                }
                field("Customer No."; Rec."Customer No.")
                {
                    ToolTip = 'Specifies the customer number.';
                }
                field("Recipient Email"; Rec."Recipient Email")
                {
                    ToolTip = 'Specifies the recipient email address.';
                }
                field("Country/Region Code"; Rec."Country/Region Code")
                {
                    ToolTip = 'Specifies the country of delivery that the MSDS language was taken from.';
                }
                field("Language Code"; Rec."Language Code")
                {
                    ToolTip = 'Specifies the language code used for MSDS lookup.';
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Specifies the current dispatch status.';
                }
                field("Line Count"; Rec."Line Count")
                {
                    ToolTip = 'Specifies the number of lines in this dispatch.';
                }
                field("Retry Count"; Rec."Retry Count")
                {
                    ToolTip = 'Specifies the number of send attempts.';
                }
                field("Sent At"; Rec."Sent At")
                {
                    ToolTip = 'Specifies when the dispatch was sent.';
                }
                field("Error Text"; Rec."Error Text")
                {
                    ToolTip = 'Specifies the last error message if dispatch failed.';
                }
            }
        }
    }

    actions
    {
        area(Navigation)
        {
            action(ShowInvoice)
            {
                Caption = 'Show Invoice';
                ApplicationArea = All;
                Image = Invoice;
                ToolTip = 'Opens the posted sales invoice after which the dispatch was created.';
                Enabled = Rec."Sales Invoice No." <> '';

                trigger OnAction()
                var
                    MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
                begin
                    MSDSDispatchMgt.ShowSalesInvoice(Rec);
                end;
            }
        }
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
                    DispatchProcessor: Codeunit "MSDS Dispatch Processor";
                begin
                    DispatchProcessor.ProcessAllNow();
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
                ToolTip = 'Re-checks missing MSDS documents and recipient email, returning the failed dispatch to Queued if resolved.';

                trigger OnAction()
                var
                    MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
                begin
                    MSDSDispatchMgt.RetryDispatch(Rec);
                    CurrPage.Update(false);
                end;
            }
        }
    }
}
