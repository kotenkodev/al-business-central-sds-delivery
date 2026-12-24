namespace MsdsDispatch.Setup;

using Microsoft.Foundation.Address;
using System.Threading;

page 50535 "MSDS Setup Card"
{
    Caption = 'MSDS Setup';
    PageType = Card;
    SourceTable = "MSDS Setup";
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
                    ToolTip = 'Specifies the current status of the MSDS background jobs.';
                }
            }
            group(General)
            {
                Caption = 'General';
                field(Enabled; Rec.Enabled)
                {
                    ToolTip = 'Specifies whether MSDS dispatch is enabled.';
                }
                field("Warning Days"; Rec."Warning Days")
                {
                    ToolTip = 'Specifies how many days before Valid Until a warning is shown.';
                }
                field("Max Retries"; Rec."Max Retries")
                {
                    ToolTip = 'Specifies the maximum number of times to retry an MSDS dispatch.';
                }
                field("Storage Type"; Rec."Storage Type")
                {
                    ToolTip = 'Specifies the storage type for MSDS documents.';
                    trigger OnValidate()
                    begin
                        CurrPage.Update(false);
                    end;
                }
            }
            group(Dispatch)
            {
                Caption = 'Dispatch';
                field("Max File Size (MB)"; Rec."Max File Size (MB)")
                {
                    ToolTip = 'Specifies the maximum file size in MB for MSDS documents.';
                }
                field("Sender Type"; Rec."Sender Type")
                {
                    ToolTip = 'Specifies the sender type for MSDS dispatch.';
                }
            }
            group(AzureBlobStorage)
            {
                Caption = 'Azure Blob Storage';
                Visible = Rec."Storage Type" = Rec."Storage Type"::AzureBlob;

                field("Azure Blob Endpoint"; Rec."Azure Blob Endpoint")
                {
                    ToolTip = 'Specifies the endpoint URL of a storage that is not in the Azure cloud, such as a local emulator. Leave it empty for the Azure cloud.';
                }
                field("Azure Blob Container"; Rec."Azure Blob Container")
                {
                    ToolTip = 'Specifies the Azure Blob container name for MSDS document storage.';
                }
                field("Azure Storage Account"; Rec."Azure Storage Account")
                {
                    ToolTip = 'Specifies the Azure Storage account name.';
                }
                field(AzureStorageKey; AzureStorageKeyInput)
                {
                    Caption = 'Azure Storage Key';
                    ApplicationArea = All;
                    ExtendedDatatype = Masked;
                    ToolTip = 'Specifies the Azure Storage shared key.';

                    trigger OnValidate()
                    begin
                        if AzureStorageKeyInput = MaskedPlaceholderLbl then
                            exit;

                        Rec.SetAzureStorageKey(AzureStorageKeyInput);
                        if AzureStorageKeyInput <> '' then
                            AzureStorageKeyInput := MaskedPlaceholderLbl;
                    end;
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
                ToolTip = 'Creates if missing and activates the MSDS background Job Queue entries.';

                trigger OnAction()
                var
                    MSDSInstall: Codeunit "MSDS Install";
                begin
                    MSDSInstall.SetBackgroundJobsEnabled(true);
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
                ToolTip = 'Puts the MSDS background Job Queue entries on hold.';

                trigger OnAction()
                var
                    MSDSInstall: Codeunit "MSDS Install";
                begin
                    MSDSInstall.SetBackgroundJobsEnabled(false);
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
                ToolTip = 'Opens the Job Queue Entries filtered to MSDS background jobs.';

                trigger OnAction()
                var
                    JobQueueEntry: Record "Job Queue Entry";
                    MSDSInstall: Codeunit "MSDS Install";
                begin
                    MSDSInstall.FilterMSDSJobQueueEntries(JobQueueEntry);
                    Page.Run(Page::"Job Queue Entries", JobQueueEntry);
                end;
            }
        }
        area(Navigation)
        {
            action(CountryLanguages)
            {
                ApplicationArea = All;
                Caption = 'Countries/Regions';
                Image = CountryRegion;
                RunObject = page "Countries/Regions";
                ToolTip = 'Opens the countries and regions to set the MSDS language for each country of delivery.';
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
        if Rec.HasAzureStorageKey() then
            AzureStorageKeyInput := MaskedPlaceholderLbl
        else
            AzureStorageKeyInput := '';
    end;

    local procedure UpdateBackgroundStatus()
    var
        MSDSInstall: Codeunit "MSDS Install";
    begin
        BackgroundStatusText := MSDSInstall.GetBackgroundJobsStatus(BackgroundStatusStyle);
    end;

    var
        BackgroundStatusText: Text;
        BackgroundStatusStyle: Text;
        [NonDebuggable]
        AzureStorageKeyInput: Text;
        MaskedPlaceholderLbl: Label '********', Locked = true;
}
