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
                field(Status; Rec.Status)
                {
                    StyleExpr = StatusStyle;
                    ToolTip = 'Specifies the current dispatch status.';
                }
                field("Error Text"; Rec."Error Text")
                {
                    StyleExpr = StatusStyle;
                    ToolTip = 'Specifies the last error message if dispatch failed.';
                }
                field("Customer No."; Rec."Customer No.")
                {
                    ToolTip = 'Specifies the customer number.';
                }
                field("Customer Name"; Rec."Customer Name")
                {
                    ToolTip = 'Specifies the customer name.';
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
                field(Reason; Rec.Reason)
                {
                    ToolTip = 'Specifies why the dispatch was created.';
                }
                field("Language Code"; Rec."Language Code")
                {
                    ToolTip = 'Specifies the language code used for MSDS lookup.';
                }
                field("Recipient Email"; Rec."Recipient Email")
                {
                    ToolTip = 'Specifies the recipient email address.';
                }
                field("Created At"; Rec."Created At")
                {
                    ToolTip = 'Specifies when the dispatch was created.';
                }
                field("Sent At"; Rec."Sent At")
                {
                    ToolTip = 'Specifies when the dispatch was sent.';
                }
                field("Order No."; Rec."Order No.")
                {
                    ToolTip = 'Specifies the sales order that the invoice was posted from.';
                }
                field("Country/Region Code"; Rec."Country/Region Code")
                {
                    ToolTip = 'Specifies the country of delivery that the MSDS language was taken from.';
                }
                field("Line Count"; Rec."Line Count")
                {
                    ToolTip = 'Specifies the number of lines in this dispatch.';
                }
                field("Retry Count"; Rec."Retry Count")
                {
                    ToolTip = 'Specifies the number of send attempts.';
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
                    Message(DispatchProcessor.GetSummary());
                end;
            }
            action(SendNow)
            {
                Caption = 'Send Now';
                ApplicationArea = All;
                Image = SendMail;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Sends the selected queued and failed dispatches now, without the rest of the queue.';
                Enabled = (Rec.Status = Rec.Status::Queued) or (Rec.Status = Rec.Status::Failed);

                trigger OnAction()
                var
                    SelectedDispatch: Record "MSDS Dispatch";
                    DispatchProcessor: Codeunit "MSDS Dispatch Processor";
                begin
                    CurrPage.SetSelectionFilter(SelectedDispatch);
                    DispatchProcessor.SendNow(SelectedDispatch);
                    CurrPage.Update(false);
                    Message(DispatchProcessor.GetSummary());
                end;
            }
            action(Retry)
            {
                Caption = 'Retry';
                ApplicationArea = All;
                Image = Refresh;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Re-checks missing MSDS documents and recipient email of the selected failed dispatches, returning them to Queued if resolved.';
                Enabled = Rec.Status = Rec.Status::Failed;

                trigger OnAction()
                var
                    SelectedDispatch: Record "MSDS Dispatch";
                    MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
                    QueuedCount: Integer;
                    FailedCount: Integer;
                begin
                    CurrPage.SetSelectionFilter(SelectedDispatch);
                    MSDSDispatchMgt.RetryDispatches(SelectedDispatch, QueuedCount, FailedCount);
                    CurrPage.Update(false);
                    Message(RetryResultMsg, QueuedCount, FailedCount);
                end;
            }
        }
    }

    views
    {
        view(FailedDispatches)
        {
            Caption = 'Failed';
            Filters = where(Status = const(Failed));
        }
        view(QueuedDispatches)
        {
            Caption = 'Queued';
            Filters = where(Status = const(Queued));
        }
        view(SentDispatches)
        {
            Caption = 'Sent';
            Filters = where(Status = const(Sent));
        }
    }

    var
        RetryResultMsg: Label 'Queued again: %1. Still failed: %2.', Comment = '%1 = number of dispatches returned to the queue, %2 = number of dispatches that stay failed';
        StatusStyle: Text;

    trigger OnOpenPage()
    begin
        // Not in SourceTableView: a caller that passes a record would replace the sorting.
        Rec.SetCurrentKey("Entry No.");
        Rec.Ascending(false);
    end;

    trigger OnAfterGetRecord()
    begin
        case Rec.Status of
            Rec.Status::Failed:
                StatusStyle := Format(PageStyle::Unfavorable);
            Rec.Status::Sent:
                StatusStyle := Format(PageStyle::Favorable);
            Rec.Status::Skipped:
                StatusStyle := Format(PageStyle::Subordinate);
            else
                StatusStyle := Format(PageStyle::Standard);
        end;
    end;
}
