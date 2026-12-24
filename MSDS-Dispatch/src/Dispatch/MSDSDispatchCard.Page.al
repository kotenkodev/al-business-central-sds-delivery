namespace MsdsDispatch.Dispatch;

page 50533 "MSDS Dispatch Card"
{
    Caption = 'MSDS Dispatch';
    PageType = Card;
    SourceTable = "MSDS Dispatch";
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
                field("Created At"; Rec."Created At")
                {
                    ToolTip = 'Specifies when the dispatch was created.';
                }
                field(Reason; Rec.Reason)
                {
                    ToolTip = 'Specifies why the dispatch was created (Invoice, Update or Manual).';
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
                field("External Document No."; Rec."External Document No.")
                {
                    ToolTip = 'Specifies the order reference given by the customer, copied from the invoice.';
                }
                field("Customer No."; Rec."Customer No.")
                {
                    ToolTip = 'Specifies the customer number.';
                }
                field("Customer Name"; Rec."Customer Name")
                {
                    ToolTip = 'Specifies the customer name.';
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
                    ToolTip = 'Specifies the language code used to look up MSDS documents.';
                }
                field("Line Count"; Rec."Line Count")
                {
                    ToolTip = 'Specifies the number of lines in this dispatch.';
                }
                field("Next Retry At"; Rec."Next Retry At")
                {
                    ToolTip = 'Specifies when the next retry attempt is scheduled.';
                }
            }
            group(Processing)
            {
                Caption = 'Processing';

                field("Retry Count"; Rec."Retry Count")
                {
                    ToolTip = 'Specifies how many send attempts have been made.';
                }
                field("Sent At"; Rec."Sent At")
                {
                    ToolTip = 'Specifies when the dispatch was sent.';
                }
                field("Trigger Document Entry No."; Rec."Trigger Document Entry No.")
                {
                    ToolTip = 'Specifies the MSDS document that triggered an Update dispatch.';
                }
            }
            part(DispatchLines; "MSDS Dispatch Lines")
            {
                SubPageLink = "Dispatch Entry No." = field("Entry No.");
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
            action(SendNow)
            {
                Caption = 'Send Now';
                ApplicationArea = All;
                Image = SendMail;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Sends this queued or failed dispatch now, without the rest of the queue.';
                Enabled = (Rec.Status = Rec.Status::Queued) or (Rec.Status = Rec.Status::Failed);

                trigger OnAction()
                var
                    SelectedDispatch: Record "MSDS Dispatch";
                    DispatchProcessor: Codeunit "MSDS Dispatch Processor";
                begin
                    SelectedDispatch.SetRange("Entry No.", Rec."Entry No.");
                    DispatchProcessor.SendNow(SelectedDispatch);
                    CurrPage.Update(false);
                    Message(DispatchProcessor.GetSummary());
                end;
            }
        }
    }

    var
        StatusStyle: Text;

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
