namespace SdsDelivery.Setup;

using SdsDelivery.Delivery;
using SdsDelivery.Documents;
using System.Threading;

codeunit 50528 "SDS Install"
{
    Subtype = Install;

    trigger OnInstallAppPerCompany()
    begin
        RunInstall();
    end;

    procedure RunInstall()
    begin
        CreateSetup();
        EnsureJobQueueEntries();
    end;

    local procedure CreateSetup()
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
    end;

    local procedure EnsureJobQueueEntries()
    begin
        EnsureJobQueueEntry(Codeunit::"SDS Delivery Processor", 'SDS Delivery Processor', 5);
        EnsureJobQueueEntry(Codeunit::"SDS Expiry Check", 'SDS Expiry Check', 1440);
    end;

    local procedure EnsureJobQueueEntry(CodeunitId: Integer; DescriptionText: Text[250]; MinutesBetweenRuns: Integer)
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
        JobQueueEntry.Status := JobQueueEntry.Status::"On Hold";
        JobQueueEntry.Insert(true);
    end;
}
