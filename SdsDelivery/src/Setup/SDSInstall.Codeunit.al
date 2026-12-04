namespace SdsDelivery.Setup;

using SdsDelivery.Delivery;
using SdsDelivery.Documents;
using System.Threading;
using System.Upgrade;

codeunit 50528 "SDS Install"
{
    Subtype = Install;

    var
        DeliveryProcessorLbl: Label 'SDS Delivery Processor';
        ExpiryCheckLbl: Label 'SDS Expiry Check';

    trigger OnInstallAppPerCompany()
    var
        SDSUpgrade: Codeunit "SDS Upgrade";
        UpgradeTag: Codeunit "Upgrade Tag";
    begin
        RunInstall();
        if not UpgradeTag.HasUpgradeTag(SDSUpgrade.GetEnsureJobQueueEntriesTag()) then
            UpgradeTag.SetUpgradeTag(SDSUpgrade.GetEnsureJobQueueEntriesTag());
        if not UpgradeTag.HasUpgradeTag(SDSUpgrade.GetRetentionPolicyTag()) then
            UpgradeTag.SetUpgradeTag(SDSUpgrade.GetRetentionPolicyTag());
    end;

    procedure RunInstall()
    var
        SDSRetentionPolicy: Codeunit "SDS Retention Policy";
    begin
        CreateSetup();
        EnsureJobQueueEntries();
        SDSRetentionPolicy.RegisterRetentionPolicy();
    end;

    local procedure CreateSetup()
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
    end;

    procedure EnsureJobQueueEntries()
    begin
        EnsureJobQueueEntry(Codeunit::"SDS Delivery Processor", DeliveryProcessorLbl, 5, 0T);
        EnsureJobQueueEntry(Codeunit::"SDS Expiry Check", ExpiryCheckLbl, 1440, 030000T);
    end;

    procedure FilterSDSJobQueueEntries(var JobQueueEntry: Record "Job Queue Entry")
    begin
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetFilter("Object ID to Run", '%1|%2', Codeunit::"SDS Delivery Processor", Codeunit::"SDS Expiry Check");
    end;

    procedure SetBackgroundJobsEnabled(Enable: Boolean)
    var
        JobQueueEntry: Record "Job Queue Entry";
    begin
        EnsureJobQueueEntries();
        FilterSDSJobQueueEntries(JobQueueEntry);
        if JobQueueEntry.FindSet() then
            repeat
                if Enable then begin
                    if JobQueueEntry.Status <> JobQueueEntry.Status::Ready then
                        JobQueueEntry.SetStatus(JobQueueEntry.Status::Ready);
                end else
                    if JobQueueEntry.Status <> JobQueueEntry.Status::"On Hold" then
                        JobQueueEntry.SetStatus(JobQueueEntry.Status::"On Hold");
            until JobQueueEntry.Next() = 0;
    end;

    procedure GetBackgroundJobsStatus(var StatusStyle: Text): Text
    var
        JobQueueEntry: Record "Job Queue Entry";
        HasError: Boolean;
        AllReady: Boolean;
        EntryCount: Integer;
    begin
        FilterSDSJobQueueEntries(JobQueueEntry);
        if not JobQueueEntry.FindSet() then begin
            StatusStyle := 'Attention';
            exit('Not Created');
        end else begin
            HasError := false;
            AllReady := true;
            EntryCount := 0;
            repeat
                EntryCount += 1;
                if JobQueueEntry.Status = JobQueueEntry.Status::Error then
                    HasError := true;
                if (JobQueueEntry.Status <> JobQueueEntry.Status::Ready) and (JobQueueEntry.Status <> JobQueueEntry.Status::"In Process") then
                    AllReady := false;
            until JobQueueEntry.Next() = 0;
            if HasError then begin
                StatusStyle := 'Unfavorable';
                exit('Error');
            end else if AllReady then begin
                StatusStyle := 'Favorable';
                exit('Enabled');
            end else begin
                StatusStyle := 'Ambiguous';
                exit('Disabled');
            end;

        end;

    end;


    local procedure EnsureJobQueueEntry(CodeunitId: Integer; DescriptionText: Text[250]; MinutesBetweenRuns: Integer; StartTime: Time)
    var
        JobQueueEntry: Record "Job Queue Entry";
    begin
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetRange("Object ID to Run", CodeunitId);
        if not JobQueueEntry.IsEmpty() then
            exit;

        JobQueueEntry.Init();
        JobQueueEntry."Object Type to Run" := JobQueueEntry."Object Type to Run"::Codeunit;
        JobQueueEntry."Object ID to Run" := CodeunitId;
        JobQueueEntry.Description := DescriptionText;
        JobQueueEntry."Recurring Job" := true;
        JobQueueEntry."Run on Mondays" := true;
        JobQueueEntry."Run on Tuesdays" := true;
        JobQueueEntry."Run on Wednesdays" := true;
        JobQueueEntry."Run on Thursdays" := true;
        JobQueueEntry."Run on Fridays" := true;
        JobQueueEntry."Run on Saturdays" := true;
        JobQueueEntry."Run on Sundays" := true;
        JobQueueEntry."No. of Minutes between Runs" := MinutesBetweenRuns;
        JobQueueEntry."Maximum No. of Attempts to Run" := 3;
        JobQueueEntry."Rerun Delay (sec.)" := 60;
        if StartTime <> 0T then
            JobQueueEntry."Starting Time" := StartTime;
        JobQueueEntry.Status := JobQueueEntry.Status::"On Hold";
        JobQueueEntry.Insert(true);
    end;
}
