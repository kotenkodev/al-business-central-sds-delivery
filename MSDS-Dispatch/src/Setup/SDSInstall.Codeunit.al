namespace SdsDispatch.Setup;

using SdsDispatch.Dispatch;
using SdsDispatch.Documents;
using System.Threading;

codeunit 50528 "SDS Install"
{
    Subtype = Install;

    var
        DispatchProcessorLbl: Label 'SDS Dispatch Processor', MaxLength = 250;
        ExpiryCheckLbl: Label 'SDS Expiry Check', MaxLength = 250;
        JobsNotCreatedLbl: Label 'Not Created', Comment = 'Job queue status: SDS background jobs do not exist';
        JobsErrorLbl: Label 'Error', Comment = 'Job queue status: at least one SDS background job is in error';
        JobsEnabledLbl: Label 'Enabled', Comment = 'Job queue status: all SDS background jobs are ready or running';
        JobsDisabledLbl: Label 'Disabled', Comment = 'Job queue status: at least one SDS background job is on hold';

    trigger OnInstallAppPerCompany()
    begin
        RunInstall();
    end;

    procedure RunInstall()
    var
        SDSSetup: Record "SDS Setup";
        SDSRetentionPolicy: Codeunit "SDS Retention Policy";
    begin
        SDSSetup.GetSetup();
        EnsureJobQueueEntries();
        SDSRetentionPolicy.RegisterRetentionPolicy();
    end;

    procedure EnsureJobQueueEntries()
    begin
        EnsureJobQueueEntry(Codeunit::"SDS Dispatch Processor", DispatchProcessorLbl, 5, 0T);
        EnsureJobQueueEntry(Codeunit::"SDS Expiry Check", ExpiryCheckLbl, 1440, 030000T);
    end;

    procedure FilterSDSJobQueueEntries(var JobQueueEntry: Record "Job Queue Entry")
    begin
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetFilter("Object ID to Run", '%1|%2', Codeunit::"SDS Dispatch Processor", Codeunit::"SDS Expiry Check");
    end;

    procedure SetBackgroundJobsEnabled(Enable: Boolean)
    var
        JobQueueEntry: Record "Job Queue Entry";
        TargetStatus: Option;
    begin
        if Enable then
            TargetStatus := JobQueueEntry.Status::Ready
        else
            TargetStatus := JobQueueEntry.Status::"On Hold";

        EnsureJobQueueEntries();
        FilterSDSJobQueueEntries(JobQueueEntry);
        if JobQueueEntry.FindSet() then
            repeat
                if JobQueueEntry.Status <> TargetStatus then
                    JobQueueEntry.SetStatus(TargetStatus);
            until JobQueueEntry.Next() = 0;
    end;

    procedure GetBackgroundJobsStatus(var StatusStyle: Text): Text
    var
        JobQueueEntry: Record "Job Queue Entry";
        HasError: Boolean;
        AllReady: Boolean;
    begin
        FilterSDSJobQueueEntries(JobQueueEntry);
        if not JobQueueEntry.FindSet() then begin
            StatusStyle := 'Attention';
            exit(JobsNotCreatedLbl);
        end;

        AllReady := true;
        repeat
            if JobQueueEntry.Status = JobQueueEntry.Status::Error then
                HasError := true;
            if not (JobQueueEntry.Status in [JobQueueEntry.Status::Ready, JobQueueEntry.Status::"In Process"]) then
                AllReady := false;
        until JobQueueEntry.Next() = 0;

        if HasError then begin
            StatusStyle := 'Unfavorable';
            exit(JobsErrorLbl);
        end;
        if AllReady then begin
            StatusStyle := 'Favorable';
            exit(JobsEnabledLbl);
        end;
        StatusStyle := 'Ambiguous';
        exit(JobsDisabledLbl);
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
