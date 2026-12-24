namespace MsdsDispatch.Test.Demo;

using Microsoft.Foundation.Address;
using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Senders;
using MsdsDispatch.Setup;

page 50560 "MSDS Demo Data"
{
    PageType = Worksheet;
    ApplicationArea = All;
    UsageCategory = Administration;
    Caption = 'MSDS Demo Data (Debug)';
    AdditionalSearchTerms = 'MSDS test, MSDS scenarios, MSDS checklist';
    SourceTable = "MSDS Demo Scenario";
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(Overview)
            {
                ShowCaption = false;

                field(Sender; SenderText)
                {
                    Caption = 'Sender';
                    ToolTip = 'Specifies how Process Now sends. Stub sends nothing and always succeeds, Failing always fails, Email sends real emails.';
                    Editable = false;
                    StyleExpr = SenderStyle;
                }
                field(Queue; QueueText)
                {
                    Caption = 'Queue';
                    ToolTip = 'Specifies how many dispatches Process Now would send, and how many of them are not demo data.';
                    Editable = false;
                    StyleExpr = QueueStyle;
                }
            }
            repeater(Scenarios)
            {
                field("Code"; Rec.Code)
                {
                    ToolTip = 'Specifies the number of the scenario. The items and customers of the scenario have it in their number.';
                    Editable = false;
                }
                field(Name; Rec.Name)
                {
                    ToolTip = 'Specifies what is checked.';
                    Editable = false;
                    StyleExpr = ResultStyle;
                }
                field(SalesDocument; SalesDocumentText)
                {
                    Caption = 'Sales Document';
                    ToolTip = 'Specifies the invoice or order that you post in this scenario. Choose it to open it.';
                    Editable = false;
                    DrillDown = true;

                    trigger OnDrillDown()
                    begin
                        ShowSalesDocument();
                    end;
                }
                field(Dispatches; DispatchText)
                {
                    Caption = 'Dispatches';
                    ToolTip = 'Specifies the dispatches of the scenario by status. Choose it to open them.';
                    Editable = false;
                    DrillDown = true;

                    trigger OnDrillDown()
                    var
                        MSDSDispatch: Record "MSDS Dispatch";
                    begin
                        MSDSDispatch.SetFilter("Customer No.", ScenarioFilter());
                        Page.Run(Page::"MSDS Dispatch List", MSDSDispatch);
                    end;
                }
                field(SafetyDataSheets; VersionText)
                {
                    Caption = 'Safety Data Sheets';
                    ToolTip = 'Specifies the versions of the Safety Data Sheets of the scenario by status. Choose it to open the Safety Data Sheet, or the list when there are several.';
                    Editable = false;
                    DrillDown = true;

                    trigger OnDrillDown()
                    var
                        SDS: Record "MSDS SDS";
                        MSDSDemoData: Codeunit "MSDS Demo Data";
                    begin
                        SDS.SetFilter("No.", MSDSDemoData.GetSDSFilter(ScenarioFilter()));
                        if SDS.Count() = 1 then
                            Page.Run(Page::"MSDS SDS Card", SDS)
                        else
                            Page.Run(Page::"MSDS SDS List", SDS);
                    end;
                }
                field(Result; Rec.Result)
                {
                    ToolTip = 'Specifies the result of your check.';

                    trigger OnValidate()
                    begin
                        CurrPage.Update(true);
                    end;
                }
                field(Note; Rec.Note)
                {
                    ToolTip = 'Specifies what you noticed.';
                }
            }
            group(Details)
            {
                Caption = 'Selected Scenario';

                field(Description; Rec.Description)
                {
                    Caption = 'What Is Prepared';
                    ToolTip = 'Specifies the data that Prepare creates.';
                    Editable = false;
                    MultiLine = true;
                }
                field(Steps; Rec.Steps)
                {
                    ToolTip = 'Specifies what to do.';
                    Editable = false;
                    MultiLine = true;
                }
                field("Expected Result"; Rec."Expected Result")
                {
                    ToolTip = 'Specifies what must happen.';
                    Editable = false;
                    MultiLine = true;
                    Style = Strong;
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(Prepare)
            {
                Caption = 'Prepare';
                ToolTip = 'Creates the data of the selected scenario. Data of an earlier run is deleted first, so a scenario can be repeated.';
                Image = CreateDocument;

                trigger OnAction()
                var
                    MSDSDemoPrepare: Codeunit "MSDS Demo Prepare";
                begin
                    MSDSDemoPrepare.Prepare(Rec.Code);
                    CurrPage.Update(false);
                end;
            }
            action(PrepareAll)
            {
                Caption = 'Prepare All';
                ToolTip = 'Creates the data of all scenarios. Data of earlier runs is deleted first.';
                Image = CreateDocuments;

                trigger OnAction()
                var
                    MSDSDemoPrepare: Codeunit "MSDS Demo Prepare";
                begin
                    if not Confirm(PrepareAllQst) then
                        exit;
                    MSDSDemoPrepare.PrepareAll();
                    CurrPage.Update(false);
                end;
            }
            action(ProcessNow)
            {
                Caption = 'Process Now';
                ToolTip = 'Processes the whole queue, like Process Now in MSDS Dispatches. Asks first when this can touch other dispatches or send real emails.';
                Image = Process;

                trigger OnAction()
                var
                    DispatchProcessor: Codeunit "MSDS Dispatch Processor";
                begin
                    if not ConfirmProcessing() then
                        exit;
                    DispatchProcessor.ProcessAllNow();
                    CurrPage.Update(false);
                    Message(DispatchProcessor.GetSummary());
                end;
            }
            action(RunExpiryCheck)
            {
                Caption = 'Run Expiry Check';
                ToolTip = 'Runs the daily job that sets active documents past their date to Expired.';
                Image = CheckDuplicates;

                trigger OnAction()
                begin
                    Codeunit.Run(Codeunit::"MSDS Expiry Check");
                    CurrPage.Update(false);
                end;
            }
            action(DownloadSamplePdf)
            {
                Caption = 'Download Sample PDF';
                ToolTip = 'Downloads a small valid PDF file to try the upload with.';
                Image = ExportFile;

                trigger OnAction()
                var
                    MSDSDemoData: Codeunit "MSDS Demo Data";
                begin
                    MSDSDemoData.DownloadSamplePdf('MSDS-Sample', '1.0');
                end;
            }
            action(UseTestSender)
            {
                Caption = 'Use Test Sender';
                ToolTip = 'Sets the sender in MSDS Setup to Stub: dispatches become Sent, but no email leaves BC.';
                Image = TestFile;

                trigger OnAction()
                begin
                    SetSender("MSDS Sender Type"::Stub);
                end;
            }
            action(UseFailingSender)
            {
                Caption = 'Use Failing Sender';
                ToolTip = 'Sets the sender in MSDS Setup to Failing: every sending fails, as if the mail server did not work.';
                Image = Error;

                trigger OnAction()
                begin
                    SetSender("MSDS Sender Type"::Failing);
                end;
            }
            action(UseEmail)
            {
                Caption = 'Use Email';
                ToolTip = 'Sets the sender in MSDS Setup to Email: Process Now sends real emails.';
                Image = Email;

                trigger OnAction()
                begin
                    if Confirm(UseEmailQst, false) then
                        SetSender("MSDS Sender Type"::Email);
                end;
            }
            action(ClearTestQueue)
            {
                Caption = 'Clear Test Queue';
                ToolTip = 'Deletes all queued dispatches to example.com addresses, also those that automated tests left. Dispatches to other addresses stay.';
                Image = ClearLog;

                trigger OnAction()
                var
                    MSDSDemoPrepare: Codeunit "MSDS Demo Prepare";
                begin
                    if not Confirm(ClearTestQueueQst, false) then
                        exit;
                    Message(QueueClearedMsg, MSDSDemoPrepare.ClearTestQueue());
                    CurrPage.Update(false);
                end;
            }
            action(ClearResults)
            {
                Caption = 'Clear Results';
                ToolTip = 'Clears the results and notes of all scenarios to start a new round.';
                Image = ClearLog;

                trigger OnAction()
                var
                    MSDSDemoScenario: Record "MSDS Demo Scenario";
                begin
                    if not Confirm(ClearResultsQst, false) then
                        exit;
                    MSDSDemoScenario.ModifyAll(Result, MSDSDemoScenario.Result::" ");
                    MSDSDemoScenario.ModifyAll(Note, '');
                    MSDSDemoScenario.ModifyAll("Checked At", 0DT);
                    CurrPage.Update(false);
                end;
            }
            action(DeleteDemoData)
            {
                Caption = 'Delete Demo Data';
                ToolTip = 'Deletes the Safety Data Sheets, dispatches, unposted sales documents, items and customers of all scenarios. Posted invoices stay, with their items and customers.';
                Image = Delete;

                trigger OnAction()
                var
                    MSDSDemoPrepare: Codeunit "MSDS Demo Prepare";
                begin
                    if not Confirm(DeleteDemoDataQst, false) then
                        exit;
                    MSDSDemoPrepare.DeleteAll();
                    CurrPage.Update(false);
                end;
            }
        }
        area(Navigation)
        {
            action(OpenCustomers)
            {
                Caption = 'Open Customers';
                ToolTip = 'Opens the customers of the selected scenario.';
                Image = Customer;

                trigger OnAction()
                var
                    Customer: Record Customer;
                begin
                    Customer.SetFilter("No.", ScenarioFilter());
                    Page.Run(Page::"Customer List", Customer);
                end;
            }
            action(OpenItems)
            {
                Caption = 'Open Items';
                ToolTip = 'Opens the items of the selected scenario.';
                Image = Item;

                trigger OnAction()
                var
                    Item: Record Item;
                begin
                    Item.SetFilter("No.", ScenarioFilter());
                    Page.Run(Page::"Item List", Item);
                end;
            }
            action(OpenCountries)
            {
                Caption = 'Open Countries/Regions';
                ToolTip = 'Opens the countries of the demo data with their MSDS language.';
                Image = CountryRegion;

                trigger OnAction()
                var
                    CountryRegion: Record "Country/Region";
                begin
                    CountryRegion.SetFilter(Code, DemoCountryFilterTok);
                    Page.Run(Page::"Countries/Regions", CountryRegion);
                end;
            }
            action(OpenSetup)
            {
                Caption = 'Open MSDS Setup';
                ToolTip = 'Opens MSDS Setup.';
                Image = Setup;
                RunObject = page "MSDS Setup Card";
            }
        }
        area(Promoted)
        {
            actionref(PreparePromoted; Prepare) { }
            actionref(ProcessNowPromoted; ProcessNow) { }
            actionref(OpenCustomersPromoted; OpenCustomers) { }
            actionref(OpenItemsPromoted; OpenItems) { }
            group(PromotedSender)
            {
                Caption = 'Sender';

                actionref(UseTestSenderPromoted; UseTestSender) { }
                actionref(UseFailingSenderPromoted; UseFailingSender) { }
                actionref(UseEmailPromoted; UseEmail) { }
            }
            group(PromotedTools)
            {
                Caption = 'Tools';

                actionref(ClearTestQueuePromoted; ClearTestQueue) { }
                actionref(DownloadSamplePdfPromoted; DownloadSamplePdf) { }
                actionref(RunExpiryCheckPromoted; RunExpiryCheck) { }
                actionref(OpenCountriesPromoted; OpenCountries) { }
                actionref(OpenSetupPromoted; OpenSetup) { }
            }
            group(PromotedAll)
            {
                Caption = 'All Scenarios';

                actionref(PrepareAllPromoted; PrepareAll) { }
                actionref(ClearResultsPromoted; ClearResults) { }
                actionref(DeleteDemoDataPromoted; DeleteDemoData) { }
            }
        }
    }

    var
        DemoCountryFilterTok: Label 'DEMO-*', Locked = true;
        PrepareAllQst: Label 'Prepare all scenarios? This posts about 30 demo invoices and deletes the demo Safety Data Sheets and dispatches of earlier runs.', Comment = 'Question before the data of all demo scenarios is created';
        UseEmailQst: Label 'Process Now will then send real emails for the whole queue, and so will the background job if it is on. Do you want to continue?', Comment = 'Question before the sender is set to Email';
        ClearTestQueueQst: Label 'Delete all queued dispatches to example.com addresses?', Comment = 'Question before the test dispatches in the queue are deleted';
        QueueClearedMsg: Label 'Deleted from the queue: %1.', Comment = '%1 = number of dispatches';
        ClearResultsQst: Label 'Clear the results and notes of all scenarios?', Comment = 'Question before the results are cleared';
        DeleteDemoDataQst: Label 'Delete the demo data of all scenarios? Results and notes stay.', Comment = 'Question before the demo data is deleted';
        ProcessOthersQst: Label 'The queue has %1 dispatches that are not demo data. They will be processed too, with sender %2. Do you want to continue?', Comment = '%1 = number of dispatches, %2 = sender type';
        ProcessEmailQst: Label 'Real emails will be sent for %1 dispatches in the queue. Do you want to continue?', Comment = '%1 = number of dispatches';
        NoSalesDocumentMsg: Label 'Scenario %1 has no unposted sales document. Choose Prepare to create its data again.', Comment = '%1 = scenario code';
        QueueLbl: Label '%1 queued, %2 of them not demo data', Comment = '%1 = number of queued dispatches, %2 = number that is not demo data';
        SenderNotSetLbl: Label 'Not set, choose Use Test Sender', Comment = 'Shown when MSDS Setup has no valid sender type';
        TurnedOffLbl: Label '%1 (MSDS dispatch is turned off in MSDS Setup)', Comment = '%1 = sender type';
        QueueStyle: Text;
        QueueText: Text;
        ResultStyle: Text;
        SenderStyle: Text;
        SenderText: Text;
        DispatchText: Text;
        SalesDocumentText: Text;
        VersionText: Text;

    trigger OnOpenPage()
    var
        MSDSDemoScenarios: Codeunit "MSDS Demo Scenarios";
    begin
        MSDSDemoScenarios.LoadScenarios();
        if Rec.FindFirst() then;
    end;

    trigger OnAfterGetRecord()
    var
        MSDSDemoState: Codeunit "MSDS Demo State";
    begin
        SalesDocumentText := MSDSDemoState.GetSalesDocumentNo(Rec.Code);
        DispatchText := MSDSDemoState.GetDispatches(Rec.Code);
        VersionText := MSDSDemoState.GetDocuments(Rec.Code);
        case Rec.Result of
            Rec.Result::Passed:
                ResultStyle := Format(PageStyle::Favorable);
            Rec.Result::Problem:
                ResultStyle := Format(PageStyle::Unfavorable);
            else
                ResultStyle := Format(PageStyle::Standard);
        end;
    end;

    trigger OnAfterGetCurrRecord()
    begin
        UpdateOverview();
    end;

    local procedure UpdateOverview()
    var
        MSDSSetup: Record "MSDS Setup";
        MSDSDemoState: Codeunit "MSDS Demo State";
        OtherCount: Integer;
    begin
        MSDSSetup.GetSetup();
        SenderText := Format(MSDSSetup."Sender Type");
        if not Enum::"MSDS Sender Type".Ordinals().Contains(MSDSSetup."Sender Type".AsInteger()) then
            SenderText := SenderNotSetLbl;
        if not MSDSSetup.Enabled then
            SenderText := StrSubstNo(TurnedOffLbl, SenderText);
        SenderStyle := Format(PageStyle::Unfavorable);
        if MSDSSetup.Enabled and (MSDSSetup."Sender Type" = MSDSSetup."Sender Type"::Stub) then
            SenderStyle := Format(PageStyle::Favorable);

        OtherCount := MSDSDemoState.CountOtherQueued();
        QueueText := StrSubstNo(QueueLbl, MSDSDemoState.CountQueued(), OtherCount);
        QueueStyle := Format(PageStyle::Standard);
        if OtherCount > 0 then
            QueueStyle := Format(PageStyle::Attention);
    end;

    local procedure ConfirmProcessing(): Boolean
    var
        MSDSSetup: Record "MSDS Setup";
        MSDSDemoState: Codeunit "MSDS Demo State";
        OtherCount: Integer;
        QueuedCount: Integer;
    begin
        MSDSSetup.GetSetup();
        QueuedCount := MSDSDemoState.CountQueued();
        if (not MSDSSetup.Enabled) or (QueuedCount = 0) then
            exit(true);

        OtherCount := MSDSDemoState.CountOtherQueued();
        if OtherCount > 0 then
            if not Confirm(ProcessOthersQst, false, OtherCount, MSDSSetup."Sender Type") then
                exit(false);
        if MSDSSetup."Sender Type" = MSDSSetup."Sender Type"::Email then
            exit(Confirm(ProcessEmailQst, false, QueuedCount));
        exit(true);
    end;

    local procedure SetSender(SenderType: Enum "MSDS Sender Type")
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        MSDSSetup."Sender Type" := SenderType;
        MSDSSetup.Modify();
        CurrPage.Update(false);
    end;

    local procedure ShowSalesDocument()
    var
        SalesHeader: Record "Sales Header";
    begin
        SalesHeader.SetFilter("No.", ScenarioFilter());
        if not SalesHeader.FindFirst() then begin
            Message(NoSalesDocumentMsg, Rec.Code);
            exit;
        end;
        if SalesHeader."Document Type" = SalesHeader."Document Type"::Order then
            Page.Run(Page::"Sales Order", SalesHeader)
        else
            Page.Run(Page::"Sales Invoice", SalesHeader);
    end;

    local procedure ScenarioFilter(): Text
    var
        MSDSDemoData: Codeunit "MSDS Demo Data";
    begin
        exit(MSDSDemoData.DemoFilter(Rec.Code));
    end;
}
