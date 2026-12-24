namespace MsdsDispatch.Test.Tests;

using Microsoft.Finance.VAT.Setup;
using Microsoft.Inventory.Item;
using Microsoft.Sales.Document;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Test.Demo;
using System.TestLibraries.Utilities;

codeunit 50578 "MSDS Test Demo Data"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSDemoData: Codeunit "MSDS Demo Data";
        MSDSDemoPrepare: Codeunit "MSDS Demo Prepare";
        MSDSDemoScenarios: Codeunit "MSDS Demo Scenarios";
        MSDSDemoState: Codeunit "MSDS Demo State";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure EveryScenarioStartsWithTheDescribedData()
    var
        MSDSDemoScenario: Record "MSDS Demo Scenario";
        ExpectedStates: Dictionary of [Code[10], Text];
        ScenarioCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSDemoScenarios.LoadScenarios();
        FillExpectedStates(ExpectedStates);
        Assert.AreEqual(ExpectedStates.Count(), MSDSDemoScenario.Count(), 'Every scenario needs an expected state.');

        MSDSDemoPrepare.PrepareAll();

        foreach ScenarioCode in ExpectedStates.Keys() do
            Assert.AreEqual(ExpectedStates.Get(ScenarioCode), GetState(ScenarioCode), 'Scenario ' + ScenarioCode);
    end;

    [Test]
    procedure ScenarioCanBePreparedAgain()
    var
        StateText: Text;
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSDemoPrepare.Prepare('14');
        StateText := GetState('14');

        MSDSDemoPrepare.Prepare('14');

        Assert.AreEqual(StateText, GetState('14'), 'Invoices of the first run must not change the second run.');
    end;

    [Test]
    procedure NewVersionScenarioHasTwoRecipients()
    var
        SDSVersion: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSDemoPrepare.Prepare('14');
        SDSVersion.SetRange("SDS No.", MSDSDemoData.DemoNo('14', 'A'));
        SDSVersion.SetRange(Status, SDSVersion.Status::Draft);
        SDSVersion.FindFirst();

        Assert.AreEqual(2, MSDSDispatchMgt.CountUpdateRecipients(SDSVersion), 'The scenario text promises 2 customers.');
    end;

    [Test]
    procedure PrepareCompletesThePostingSetup()
    var
        SalesHeader: Record "Sales Header";
        VATPostingSetup: Record "VAT Posting Setup";
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSDemoPrepare.Prepare('01');
        VATPostingSetup.Get('MSDS-DEMO', 'MSDS-DEMO');
        VATPostingSetup."Sales VAT Account" := '';
        VATPostingSetup.Modify();

        MSDSDemoPrepare.Prepare('01');

        VATPostingSetup.Get('MSDS-DEMO', 'MSDS-DEMO');
        Assert.AreNotEqual('', VATPostingSetup."Sales VAT Account", 'A blank account of an earlier run must be filled in.');
        SalesHeader.Get(SalesHeader."Document Type"::Invoice, MSDSDemoData.DemoNo('01', 'INV1'));
        MSDSDemoData.PostSalesDocument(SalesHeader);
        Assert.AreEqual('Dispatches: Queued 1. Documents: Active 1.', GetState('01'), 'The prepared invoice must be posted and create a dispatch.');
    end;

    [Test]
    procedure LoadingScenariosKeepsTheResults()
    var
        MSDSDemoScenario: Record "MSDS Demo Scenario";
    begin
        MSDSDemoScenarios.LoadScenarios();
        MSDSDemoScenario.Get('01');
        MSDSDemoScenario.Validate(Result, MSDSDemoScenario.Result::Problem);
        MSDSDemoScenario.Note := 'My note';
        MSDSDemoScenario.Modify();

        MSDSDemoScenarios.LoadScenarios();

        MSDSDemoScenario.Get('01');
        Assert.AreEqual(MSDSDemoScenario.Result::Problem, MSDSDemoScenario.Result, 'The result must stay.');
        Assert.AreEqual('My note', MSDSDemoScenario.Note, 'The note must stay.');
        Assert.AreNotEqual(0DT, MSDSDemoScenario."Checked At", 'The time of the check must be set.');
    end;

    [Test]
    procedure DeletingDemoDataLeavesOtherDataAlone()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
        MSDSDemoPrepare.Prepare('12');

        MSDSDemoPrepare.DeleteAll();

        Assert.AreEqual('', GetState('12'), 'The demo data must be deleted.');
        Assert.IsFalse(Item.Get(MSDSDemoData.DemoNo('12', 'A')), 'A demo item without entries must be deleted.');
        Assert.IsTrue(SDSVersion.Get(SDSVersion."Entry No."), 'Other documents must stay.');
    end;

    [Test]
    procedure SDSCreatedFromDemoItemIsDemoData()
    var
        Item: Record Item;
        SDS: Record "MSDS SDS";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        OwnSDSNo: Code[20];
        SharedSDSNo: Code[20];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSDemoPrepare.Prepare('30');
        OwnSDSNo := MSDSDocumentMgt.CreateSDSForItem(MSDSDemoData.DemoNo('30', 'A'), 'UV ink yellow');
        SharedSDSNo := MSDSDocumentMgt.CreateSDSForItem(MSDSDemoData.DemoNo('30', 'A'), 'UV ink red');
        MSDSTestLibrary.CreateItemOfSDS(Item, SharedSDSNo);

        MSDSDemoPrepare.Prepare('30');

        Assert.IsFalse(SDS.Get(OwnSDSNo), 'An SDS that only covers a demo item must be deleted with the demo data.');
        Assert.IsTrue(SDS.Get(SharedSDSNo), 'An SDS that also covers another item must stay.');
    end;

    [Test]
    procedure OnlySDSOfScenarioOpensAsCard()
    var
        MSDSDemoDataPage: TestPage "MSDS Demo Data";
        SDSCard: TestPage "MSDS SDS Card";
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSDemoPrepare.Prepare('12');
        MSDSDemoDataPage.OpenEdit();
        MSDSDemoDataPage.GoToKey('12');
        SDSCard.Trap();

        MSDSDemoDataPage.SafetyDataSheets.Drilldown();

        SDSCard."No.".AssertEquals(MSDSDemoData.DemoNo('12', 'A'));
        SDSCard.Close();
        MSDSDemoDataPage.Close();
    end;

    [Test]
    procedure PageShowsTheSelectedScenario()
    var
        MSDSDemoDataPage: TestPage "MSDS Demo Data";
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSDemoDataPage.OpenEdit();
        MSDSDemoDataPage.GoToKey('16');

        MSDSDemoDataPage.Prepare.Invoke();

        Assert.AreEqual('Queued 2', MSDSDemoDataPage.Dispatches.Value(), 'The dispatches must be up to date.');
        Assert.AreEqual('Active 1', MSDSDemoDataPage.SafetyDataSheets.Value(), 'The documents must be up to date.');
        Assert.AreNotEqual('', MSDSDemoDataPage.Steps.Value(), 'The steps must be shown.');
        MSDSDemoDataPage.Close();
    end;

    [Test]
    [HandlerFunctions('ConfirmYesHandler')]
    procedure SalesDocumentOpensFromTheList()
    var
        MSDSDemoDataPage: TestPage "MSDS Demo Data";
        SalesInvoice: TestPage "Sales Invoice";
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSDemoPrepare.Prepare('01');
        MSDSDemoDataPage.OpenEdit();
        MSDSDemoDataPage.GoToKey('01');
        SalesInvoice.Trap();

        MSDSDemoDataPage.SalesDocument.Drilldown();

        Assert.AreEqual(MSDSDemoData.DemoNo('01', 'INV1'), SalesInvoice."No.".Value(), 'The invoice of the scenario must open.');
        SalesInvoice.Close();
        MSDSDemoDataPage.Close();
    end;

    [Test]
    procedure ClearingTheQueueKeepsOtherAddresses()
    var
        OtherDispatch: Record "MSDS Dispatch";
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSDemoPrepare.Prepare('16');
        OtherDispatch."Recipient Email" := 'someone@msds-other.example';
        OtherDispatch.Insert(true);

        MSDSDemoPrepare.ClearTestQueue();

        Assert.AreEqual('Documents: Active 1.', GetState('16'), 'Queued demo dispatches must be deleted.');
        Assert.IsTrue(OtherDispatch.Get(OtherDispatch."Entry No."), 'A dispatch to another address must stay.');
        OtherDispatch.Delete(true);
    end;

    // BC asks this when an invoice that is not posted is closed.
    [ConfirmHandler]
    procedure ConfirmYesHandler(Question: Text[1024]; var Reply: Boolean)
    begin
        Reply := true;
    end;

    local procedure GetState(ScenarioCode: Code[10]) StateText: Text
    begin
        if MSDSDemoState.GetSalesDocumentNo(ScenarioCode) <> '' then
            StateText := 'To post: 1. ';
        if MSDSDemoState.GetDispatches(ScenarioCode) <> '' then
            StateText += 'Dispatches: ' + MSDSDemoState.GetDispatches(ScenarioCode) + '. ';
        if MSDSDemoState.GetDocuments(ScenarioCode) <> '' then
            StateText += 'Documents: ' + MSDSDemoState.GetDocuments(ScenarioCode) + '.';
        exit(StateText.TrimEnd());
    end;

    local procedure FillExpectedStates(var ExpectedStates: Dictionary of [Code[10], Text])
    begin
        ExpectedStates.Add('01', 'To post: 1. Documents: Active 1.');
        ExpectedStates.Add('02', 'To post: 1. Documents: Active 2.');
        ExpectedStates.Add('03', 'To post: 1. Dispatches: Sent 1. Documents: Active 1.');
        ExpectedStates.Add('04', 'To post: 1. Documents: Active 1.');
        ExpectedStates.Add('05', 'To post: 1. Documents: Draft 1.');
        ExpectedStates.Add('06', 'Dispatches: Failed 1. Documents: Draft 1, Active 1.');
        ExpectedStates.Add('07', 'Dispatches: Failed 1. Documents: Active 1.');
        ExpectedStates.Add('08', 'Dispatches: Failed 1. Documents: Draft 1.');
        ExpectedStates.Add('09', 'Dispatches: Queued 1, Failed 1. Documents: Active 2.');
        ExpectedStates.Add('10', 'Dispatches: Failed 1. Documents: Active 1.');
        ExpectedStates.Add('11', 'Documents: Draft 1, Active 4, Superseded 1, Expired 1.');
        ExpectedStates.Add('12', 'Documents: Active 1, Superseded 2.');
        ExpectedStates.Add('13', 'Documents: Draft 4, Active 1.');
        ExpectedStates.Add('14', 'Dispatches: Sent 4. Documents: Draft 1, Active 2.');
        ExpectedStates.Add('15', 'Documents: Draft 1.');
        ExpectedStates.Add('16', 'Dispatches: Queued 2. Documents: Active 1.');
        ExpectedStates.Add('17', 'Dispatches: Queued 1. Documents: Draft 1, Active 1.');
        ExpectedStates.Add('18', 'Dispatches: Queued 1. Documents: Active 1.');
        ExpectedStates.Add('19', 'Dispatches: Queued 1. Documents: Active 1.');
        ExpectedStates.Add('20', 'Dispatches: Processing 2. Documents: Active 1.');
        ExpectedStates.Add('21', 'Dispatches: Failed 3. Documents: Active 1.');
        ExpectedStates.Add('22', 'Dispatches: Queued 1. Documents: Active 1.');
        ExpectedStates.Add('23', 'Dispatches: Queued 1, Sent 1, Failed 1, Skipped 1, Processing 1. Documents: Active 1.');
        ExpectedStates.Add('24', 'To post: 1. Dispatches: Queued 1. Documents: Active 1.');
        ExpectedStates.Add('25', 'Dispatches: Queued 1. Documents: Active 2.');
        ExpectedStates.Add('26', 'Dispatches: Sent 1. Documents: Active 2.');
        ExpectedStates.Add('27', 'Dispatches: Sent 1. Documents: Draft 1, Active 1.');
        ExpectedStates.Add('28', 'Dispatches: Failed 1. Documents: Active 2.');
        ExpectedStates.Add('29', 'Dispatches: Sent 1. Documents: Active 1.');
        ExpectedStates.Add('30', 'Dispatches: Failed 1.');
    end;
}
