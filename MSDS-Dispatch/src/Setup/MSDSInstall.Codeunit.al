namespace MsdsDispatch.Setup;

using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.Azure.Identity;
using System.Threading;

codeunit 50528 "MSDS Install"
{
    Subtype = Install;

    var
        DispatchProcessorLbl: Label 'MSDS Dispatch Processor', MaxLength = 250;
        ExpiryCheckLbl: Label 'MSDS Expiry Check', MaxLength = 250;
        JobsNotCreatedLbl: Label 'Not Created', Comment = 'Job queue status: MSDS background jobs do not exist';
        JobsErrorLbl: Label 'Error', Comment = 'Job queue status: at least one MSDS background job is in error';
        JobsEnabledLbl: Label 'Enabled', Comment = 'Job queue status: all MSDS background jobs are ready or running';
        JobsDisabledLbl: Label 'Disabled', Comment = 'Job queue status: at least one MSDS background job is on hold';
        DelegatedUserErr: Label 'A partner user with delegated access (GDAP) cannot start background jobs. Ask a licensed user of the company to choose Enable Background Processing.', Comment = 'Error on MSDS Setup. Enable Background Processing is the caption of the action.';

    trigger OnInstallAppPerCompany()
    begin
        RunInstall();
    end;

    procedure RunInstall()
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        EnsureJobQueueEntries();
    end;

    procedure EnsureJobQueueEntries()
    begin
        EnsureJobQueueEntry(Codeunit::"MSDS Dispatch Processor", DispatchProcessorLbl, 5, 0T);
        EnsureJobQueueEntry(Codeunit::"MSDS Expiry Check", ExpiryCheckLbl, 1440, 030000T);
    end;

    procedure FilterMSDSJobQueueEntries(var JobQueueEntry: Record "Job Queue Entry")
    begin
        JobQueueEntry.SetRange("Object Type to Run", JobQueueEntry."Object Type to Run"::Codeunit);
        JobQueueEntry.SetFilter("Object ID to Run", '%1|%2', Codeunit::"MSDS Dispatch Processor", Codeunit::"MSDS Expiry Check");
    end;

    procedure SetBackgroundJobsEnabled(Enable: Boolean)
    var
        JobQueueEntry: Record "Job Queue Entry";
        AzureADGraphUser: Codeunit "Azure AD Graph User";
        TargetStatus: Option;
    begin
        if Enable then begin
            CheckCanStartJobs(AzureADGraphUser.IsUserDelegated());
            TargetStatus := JobQueueEntry.Status::Ready;
        end else
            TargetStatus := JobQueueEntry.Status::"On Hold";

        EnsureJobQueueEntries();
        FilterMSDSJobQueueEntries(JobQueueEntry);
        if JobQueueEntry.FindSet() then
            repeat
                if JobQueueEntry.Status <> TargetStatus then
                    JobQueueEntry.SetStatus(TargetStatus);
            until JobQueueEntry.Next() = 0;
    end;

    procedure CheckCanStartJobs(IsDelegatedUser: Boolean)
    begin
        if IsDelegatedUser then
            Error(DelegatedUserErr);
    end;

    procedure GetBackgroundJobsStatus(var StatusStyle: Text): Text
    var
        JobQueueEntry: Record "Job Queue Entry";
        HasError: Boolean;
        AllReady: Boolean;
    begin
        FilterMSDSJobQueueEntries(JobQueueEntry);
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
