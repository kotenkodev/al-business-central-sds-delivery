namespace SdsDelivery.Setup;

using System.Threading;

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
            group(BackgroundProcessing)
            {
                Caption = 'Background Processing';

                field(BackgroundStatus; BackgroundStatusText)
                {
                    Caption = 'Job Queue Status';
                    ApplicationArea = All;
                    Editable = false;
                    StyleExpr = BackgroundStatusStyle;
                    ToolTip = 'Specifies the current status of the SDS background jobs.';
                }
            }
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

    actions
    {
        area(Processing)
        {
            action(EnableBackgroundProcessing)
            {
                ApplicationArea = All;
                Caption = 'Enable Background Processing';
                Image = Start;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Creates if missing and activates the SDS background Job Queue entries.';

                trigger OnAction()
                var
                    SDSInstall: Codeunit "SDS Install";
                begin
                    SDSInstall.SetBackgroundJobsEnabled(true);
                    UpdateBackgroundStatus();
                    CurrPage.Update(false);
                end;
            }
            action(DisableBackgroundProcessing)
            {
                ApplicationArea = All;
                Caption = 'Disable Background Processing';
                Image = Pause;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Puts the SDS background Job Queue entries on hold.';

                trigger OnAction()
                var
                    SDSInstall: Codeunit "SDS Install";
                begin
                    SDSInstall.SetBackgroundJobsEnabled(false);
                    UpdateBackgroundStatus();
                    CurrPage.Update(false);
                end;
            }
            action(OpenJobQueueEntries)
            {
                ApplicationArea = All;
                Caption = 'Job Queue Entries';
                Image = JobListSetup;
                Promoted = true;
                PromotedCategory = Process;
                ToolTip = 'Opens the Job Queue Entries filtered to SDS background jobs.';

                trigger OnAction()
                var
                    JobQueueEntry: Record "Job Queue Entry";
                    SDSInstall: Codeunit "SDS Install";
                begin
                    SDSInstall.FilterSDSJobQueueEntries(JobQueueEntry);
                    Page.Run(Page::"Job Queue Entries", JobQueueEntry);
                end;
            }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.GetSetup();
        UpdateBackgroundStatus();
    end;

    trigger OnAfterGetRecord()
    begin
        UpdateBackgroundStatus();
    end;

    local procedure UpdateBackgroundStatus()
    var
        SDSInstall: Codeunit "SDS Install";
    begin
        BackgroundStatusText := SDSInstall.GetBackgroundJobsStatus(BackgroundStatusStyle);
    end;

    var
        BackgroundStatusText: Text;
        BackgroundStatusStyle: Text;
}
