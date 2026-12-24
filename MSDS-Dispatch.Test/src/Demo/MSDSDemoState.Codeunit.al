namespace MsdsDispatch.Test.Demo;

using Microsoft.Sales.Document;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;

codeunit 50577 "MSDS Demo State"
{
    var
        MSDSDemoData: Codeunit "MSDS Demo Data";
        StatusCountTok: Label '%1 %2', Locked = true;

    procedure GetSalesDocumentNo(ScenarioCode: Code[10]): Code[20]
    var
        SalesHeader: Record "Sales Header";
    begin
        SalesHeader.SetFilter("No.", MSDSDemoData.DemoFilter(ScenarioCode));
        SalesHeader.SetLoadFields("No.");
        if SalesHeader.FindFirst() then
            exit(SalesHeader."No.");
    end;

    procedure CountQueued(): Integer
    var
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        MSDSDispatch.SetRange(Status, MSDSDispatch.Status::Queued);
        exit(MSDSDispatch.Count());
    end;

    procedure CountOtherQueued(): Integer
    var
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        MSDSDispatch.SetRange(Status, MSDSDispatch.Status::Queued);
        MSDSDispatch.SetFilter("Customer No.", '<>' + MSDSDemoData.AllDemoFilter());
        exit(MSDSDispatch.Count());
    end;

    procedure GetDispatches(ScenarioCode: Code[10]) Result: Text
    var
        MSDSDispatch: Record "MSDS Dispatch";
        Status: Enum "MSDS Dispatch Status";
        Ordinal: Integer;
    begin
        MSDSDispatch.SetFilter("Customer No.", MSDSDemoData.DemoFilter(ScenarioCode));
        foreach Ordinal in Enum::"MSDS Dispatch Status".Ordinals() do begin
            Status := Enum::"MSDS Dispatch Status".FromInteger(Ordinal);
            MSDSDispatch.SetRange(Status, Status);
            AppendCount(Result, Format(Status), MSDSDispatch.Count());
        end;
    end;

    procedure GetDocuments(ScenarioCode: Code[10]) Result: Text
    var
        SDSVersion: Record "MSDS SDS Version";
        Status: Enum "MSDS Document Status";
        Ordinal: Integer;
    begin
        SDSVersion.SetFilter("SDS No.", MSDSDemoData.GetSDSFilter(MSDSDemoData.DemoFilter(ScenarioCode)));
        foreach Ordinal in Enum::"MSDS Document Status".Ordinals() do begin
            Status := Enum::"MSDS Document Status".FromInteger(Ordinal);
            SDSVersion.SetRange(Status, Status);
            AppendCount(Result, Format(Status), SDSVersion.Count());
        end;
    end;

    local procedure AppendCount(var Result: Text; StatusText: Text; Number: Integer)
    begin
        if Number = 0 then
            exit;
        if Result <> '' then
            Result += ', ';
        Result += StrSubstNo(StatusCountTok, StatusText, Number);
    end;
}
