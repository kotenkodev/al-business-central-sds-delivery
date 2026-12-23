namespace SdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using SdsDispatch.Dispatch;
using SdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50555 "SDS Test Update"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure ActivateNewVersionCreatesUpdateDispatches()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDispatchLine: Record "SDS Dispatch Line";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 10, 1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSDocument1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSDocument2);

        SDSDispatch.SetRange("Customer No.", Customer."No.");
        SDSDispatch.SetRange(Reason, SDSDispatch.Reason::Update);
        SDSDispatch.SetRange("Trigger Document Entry No.", SDSDocument2."Entry No.");
        Assert.RecordCount(SDSDispatch, 1);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Queued, SDSDispatch.Status, 'Update dispatch should start as Queued.');

        SDSDispatchLine.SetRange("Dispatch Entry No.", SDSDispatch."Entry No.");
        Assert.RecordCount(SDSDispatchLine, 1);
        SDSDispatchLine.FindFirst();
        Assert.AreEqual(SDSDocument2."Entry No.", SDSDispatchLine."SDS Document Entry No.", 'Line should point to new SDS version.');
    end;

    [Test]
    procedure FirstActivationCreatesNoUpdateDispatches()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSDocument);

        SDSDispatch.SetRange("Customer No.", Customer."No.");
        SDSDispatch.SetRange(Reason, SDSDispatch.Reason::Update);
        Assert.RecordIsEmpty(SDSDispatch);
    end;

    [Test]
    procedure OnlyCustomersFromLast12MonthsGetUpdate()
    var
        OldCustomer: Record Customer;
        RecentCustomer: Record Customer;
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(OldCustomer, true, 'old@example.com', LangCode);
        SDSTestLibrary.CreateCustomer(RecentCustomer, true, 'recent@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);

        SDSTestLibrary.CreatePostedInvoiceWithDate(OldCustomer."No.", Item."No.", CalcDate('<-13M>', Today()), 1);
        SDSTestLibrary.CreatePostedInvoiceWithDate(RecentCustomer."No.", Item."No.", CalcDate('<-2M>', Today()), 1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSDocument1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSDocument2);

        SDSDispatch.SetRange("Customer No.", OldCustomer."No.");
        SDSDispatch.SetRange(Reason, SDSDispatch.Reason::Update);
        Assert.RecordIsEmpty(SDSDispatch);

        SDSDispatch.SetRange("Customer No.", RecentCustomer."No.");
        Assert.RecordCount(SDSDispatch, 1);
    end;

    [Test]
    procedure CustomerWithDispatchDisabledGetsNoUpdate()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, false, 'disabled@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSDocument1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSDocument2);

        SDSDispatch.SetRange("Customer No.", Customer."No.");
        SDSDispatch.SetRange(Reason, SDSDispatch.Reason::Update);
        Assert.RecordIsEmpty(SDSDispatch);
    end;

    [Test]
    procedure MultipleCustomersGetUpdateWithoutEntryNoCollision()
    var
        Customer1: Record Customer;
        Customer2: Record Customer;
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer1, true, 'c1@example.com', LangCode);
        SDSTestLibrary.CreateCustomer(Customer2, true, 'c2@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer1."No.", Item."No.", Today() - 5, 1);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer2."No.", Item."No.", Today() - 3, 1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSDocument1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSDocument2);

        SDSDispatch.SetRange(Reason, SDSDispatch.Reason::Update);
        SDSDispatch.SetRange("Trigger Document Entry No.", SDSDocument2."Entry No.");
        Assert.RecordCount(SDSDispatch, 2);
    end;

    [Test]
    procedure UpdateOnlySentToCustomersWithMatchingLanguage()
    var
        CustomerLangA: Record Customer;
        CustomerLangB: Record Customer;
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        LangA: Code[10];
        LangB: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangA := SDSTestLibrary.GetTestLanguageCode();
        LangB := SDSTestLibrary.GetTestLanguageCode('SDS2');
        SDSTestLibrary.CreateCustomer(CustomerLangA, true, 'a@example.com', LangA);
        SDSTestLibrary.CreateCustomer(CustomerLangB, true, 'b@example.com', LangB);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(CustomerLangA."No.", Item."No.", Today() - 5, 1);
        SDSTestLibrary.CreatePostedInvoiceWithDate(CustomerLangB."No.", Item."No.", Today() - 5, 1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', SDSDocument1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V2', SDSDocument2);

        SDSDispatch.SetRange(Reason, SDSDispatch.Reason::Update);
        SDSDispatch.SetRange("Trigger Document Entry No.", SDSDocument2."Entry No.");
        SDSDispatch.SetRange("Customer No.", CustomerLangA."No.");
        Assert.RecordCount(SDSDispatch, 1);

        SDSDispatch.SetRange("Customer No.", CustomerLangB."No.");
        Assert.RecordIsEmpty(SDSDispatch);
    end;

    [Test]
    procedure ActivatingNewLanguageSendsUpdateToCustomersWithThatLanguage()
    var
        CustomerChangedToLangB: Record Customer;
        CustomerStayedOnLangA: Record Customer;
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocumentLangA: Record "SDS Document";
        SDSDocumentLangB: Record "SDS Document";
        LangA: Code[10];
        LangB: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangA := SDSTestLibrary.GetTestLanguageCode();
        LangB := SDSTestLibrary.GetTestLanguageCode('SDS2');
        SDSTestLibrary.CreateCustomer(CustomerChangedToLangB, true, 'changed@example.com', LangA);
        SDSTestLibrary.CreateCustomer(CustomerStayedOnLangA, true, 'stayed@example.com', LangA);
        SDSTestLibrary.CreateSDSItem(Item, true);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', SDSDocumentLangA);

        SDSTestLibrary.CreatePostedInvoiceWithDate(CustomerChangedToLangB."No.", Item."No.", Today() - 5, 1);
        SDSTestLibrary.CreatePostedInvoiceWithDate(CustomerStayedOnLangA."No.", Item."No.", Today() - 5, 1);

        CustomerChangedToLangB.Validate("Language Code", LangB);
        CustomerChangedToLangB.Modify();

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangB, 'V1', SDSDocumentLangB);

        SDSDispatch.SetRange(Reason, SDSDispatch.Reason::Update);
        SDSDispatch.SetRange("Trigger Document Entry No.", SDSDocumentLangB."Entry No.");
        SDSDispatch.SetRange("Customer No.", CustomerChangedToLangB."No.");
        Assert.RecordCount(SDSDispatch, 1);

        SDSDispatch.SetRange("Customer No.", CustomerStayedOnLangA."No.");
        Assert.RecordIsEmpty(SDSDispatch);
    end;

    [Test]
    procedure ActivatingNewVersionSkipsQueuedUpdatesFromPreviousVersion()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocument3: Record "SDS Document";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSDocument1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSDocument2);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V3', SDSDocument3);

        SDSDispatch.SetRange("Customer No.", Customer."No.");
        SDSDispatch.SetRange(Reason, SDSDispatch.Reason::Update);
        SDSDispatch.SetRange("Trigger Document Entry No.", SDSDocument2."Entry No.");
        Assert.RecordCount(SDSDispatch, 1);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Skipped, SDSDispatch.Status, 'Queued update for superseded V2 must become Skipped.');

        SDSDispatch.SetRange("Trigger Document Entry No.", SDSDocument3."Entry No.");
        Assert.RecordCount(SDSDispatch, 1);
        SDSDispatch.FindFirst();
        Assert.AreEqual(SDSDispatch.Status::Queued, SDSDispatch.Status, 'New update for V3 must be Queued.');
    end;

    [Test]
    procedure ActivatingNewVersionSupersedesExpiredDocument()
    var
        Item: Record Item;
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        LangCode: Code[10];
    begin
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateSDSItem(Item, true);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSDocument1);
        SDSDocument1.Status := SDSDocument1.Status::Expired;
        SDSDocument1.Modify();

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSDocument2);

        SDSDocument1.Get(SDSDocument1."Entry No.");
        Assert.AreEqual(SDSDocument1.Status::Superseded, SDSDocument1.Status, 'Expired document must be marked Superseded when replaced.');
    end;

    [Test]
    procedure ActivatingNewVersionSkipsFailedUpdatesFromPreviousVersion()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocument3: Record "SDS Document";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSDocument1);

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSDocument2);

        SDSDispatch.SetRange("Customer No.", Customer."No.");
        SDSDispatch.SetRange(Reason, SDSDispatch.Reason::Update);
        SDSDispatch.SetRange("Trigger Document Entry No.", SDSDocument2."Entry No.");
        SDSDispatch.FindFirst();
        SDSDispatch.Status := SDSDispatch.Status::Failed;
        SDSDispatch.Modify();

        SDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V3', SDSDocument3);

        SDSDispatch.Get(SDSDispatch."Entry No.");
        Assert.AreEqual(SDSDispatch.Status::Skipped, SDSDispatch.Status, 'Failed update for superseded V2 must become Skipped.');

        SDSDispatch.Reset();
        SDSDispatch.SetRange("Customer No.", Customer."No.");
        SDSDispatch.SetRange(Reason, SDSDispatch.Reason::Update);
        SDSDispatch.SetRange("Trigger Document Entry No.", SDSDocument3."Entry No.");
        Assert.RecordCount(SDSDispatch, 1);
    end;
}
