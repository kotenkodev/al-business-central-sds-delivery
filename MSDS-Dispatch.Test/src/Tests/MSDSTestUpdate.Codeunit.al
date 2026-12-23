namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50555 "MSDS Test Update"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure ActivateNewVersionCreatesUpdateDispatches()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        MSDSDocument1: Record "MSDS Document";
        MSDSDocument2: Record "MSDS Document";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 10, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', MSDSDocument1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', MSDSDocument2);

        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", MSDSDocument2."Entry No.");
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'Update dispatch should start as Queued.');

        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(MSDSDocument2."Entry No.", MSDSDispatchLine."MSDS Document Entry No.", 'Line should point to new MSDS version.');
    end;

    [Test]
    procedure FirstActivationCreatesNoUpdateDispatches()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', MSDSDocument);

        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure OnlyCustomersFromLast12MonthsGetUpdate()
    var
        OldCustomer: Record Customer;
        RecentCustomer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument1: Record "MSDS Document";
        MSDSDocument2: Record "MSDS Document";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(OldCustomer, true, 'old@example.com', LangCode);
        MSDSTestLibrary.CreateCustomer(RecentCustomer, true, 'recent@example.com', LangCode);
        MSDSTestLibrary.CreateMSDSItem(Item, true);

        MSDSTestLibrary.CreatePostedInvoiceWithDate(OldCustomer."No.", Item."No.", CalcDate('<-13M>', Today()), 1);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(RecentCustomer."No.", Item."No.", CalcDate('<-2M>', Today()), 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', MSDSDocument1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', MSDSDocument2);

        MSDSDispatch.SetRange("Customer No.", OldCustomer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        Assert.RecordIsEmpty(MSDSDispatch);

        MSDSDispatch.SetRange("Customer No.", RecentCustomer."No.");
        Assert.RecordCount(MSDSDispatch, 1);
    end;

    [Test]
    procedure CustomerWithDispatchDisabledGetsNoUpdate()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument1: Record "MSDS Document";
        MSDSDocument2: Record "MSDS Document";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, false, 'disabled@example.com', LangCode);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', MSDSDocument1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', MSDSDocument2);

        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure MultipleCustomersGetUpdateWithoutEntryNoCollision()
    var
        Customer1: Record Customer;
        Customer2: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument1: Record "MSDS Document";
        MSDSDocument2: Record "MSDS Document";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer1, true, 'c1@example.com', LangCode);
        MSDSTestLibrary.CreateCustomer(Customer2, true, 'c2@example.com', LangCode);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer1."No.", Item."No.", Today() - 5, 1);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer2."No.", Item."No.", Today() - 3, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', MSDSDocument1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', MSDSDocument2);

        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", MSDSDocument2."Entry No.");
        Assert.RecordCount(MSDSDispatch, 2);
    end;

    [Test]
    procedure UpdateOnlySentToCustomersWithMatchingLanguage()
    var
        CustomerLangA: Record Customer;
        CustomerLangB: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument1: Record "MSDS Document";
        MSDSDocument2: Record "MSDS Document";
        LangA: Code[10];
        LangB: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDS2');
        MSDSTestLibrary.CreateCustomer(CustomerLangA, true, 'a@example.com', LangA);
        MSDSTestLibrary.CreateCustomer(CustomerLangB, true, 'b@example.com', LangB);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(CustomerLangA."No.", Item."No.", Today() - 5, 1);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(CustomerLangB."No.", Item."No.", Today() - 5, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', MSDSDocument1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V2', MSDSDocument2);

        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", MSDSDocument2."Entry No.");
        MSDSDispatch.SetRange("Customer No.", CustomerLangA."No.");
        Assert.RecordCount(MSDSDispatch, 1);

        MSDSDispatch.SetRange("Customer No.", CustomerLangB."No.");
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure ActivatingNewLanguageSendsUpdateToCustomersWithThatLanguage()
    var
        CustomerChangedToLangB: Record Customer;
        CustomerStayedOnLangA: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocumentLangA: Record "MSDS Document";
        MSDSDocumentLangB: Record "MSDS Document";
        LangA: Code[10];
        LangB: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDS2');
        MSDSTestLibrary.CreateCustomer(CustomerChangedToLangB, true, 'changed@example.com', LangA);
        MSDSTestLibrary.CreateCustomer(CustomerStayedOnLangA, true, 'stayed@example.com', LangA);
        MSDSTestLibrary.CreateMSDSItem(Item, true);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', MSDSDocumentLangA);

        MSDSTestLibrary.CreatePostedInvoiceWithDate(CustomerChangedToLangB."No.", Item."No.", Today() - 5, 1);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(CustomerStayedOnLangA."No.", Item."No.", Today() - 5, 1);

        CustomerChangedToLangB.Validate("Language Code", LangB);
        CustomerChangedToLangB.Modify();

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangB, 'V1', MSDSDocumentLangB);

        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", MSDSDocumentLangB."Entry No.");
        MSDSDispatch.SetRange("Customer No.", CustomerChangedToLangB."No.");
        Assert.RecordCount(MSDSDispatch, 1);

        MSDSDispatch.SetRange("Customer No.", CustomerStayedOnLangA."No.");
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure ActivatingNewVersionSkipsQueuedUpdatesFromPreviousVersion()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument1: Record "MSDS Document";
        MSDSDocument2: Record "MSDS Document";
        MSDSDocument3: Record "MSDS Document";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', MSDSDocument1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', MSDSDocument2);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V3', MSDSDocument3);

        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", MSDSDocument2."Entry No.");
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Skipped, MSDSDispatch.Status, 'Queued update for superseded V2 must become Skipped.');

        MSDSDispatch.SetRange("Trigger Document Entry No.", MSDSDocument3."Entry No.");
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'New update for V3 must be Queued.');
    end;

    [Test]
    procedure ActivatingNewVersionSupersedesExpiredDocument()
    var
        Item: Record Item;
        MSDSDocument1: Record "MSDS Document";
        MSDSDocument2: Record "MSDS Document";
        LangCode: Code[10];
    begin
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateMSDSItem(Item, true);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', MSDSDocument1);
        MSDSDocument1.Status := MSDSDocument1.Status::Expired;
        MSDSDocument1.Modify();

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', MSDSDocument2);

        MSDSDocument1.Get(MSDSDocument1."Entry No.");
        Assert.AreEqual(MSDSDocument1.Status::Superseded, MSDSDocument1.Status, 'Expired document must be marked Superseded when replaced.');
    end;

    [Test]
    procedure ActivatingNewVersionSkipsFailedUpdatesFromPreviousVersion()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument1: Record "MSDS Document";
        MSDSDocument2: Record "MSDS Document";
        MSDSDocument3: Record "MSDS Document";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', MSDSDocument1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', MSDSDocument2);

        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", MSDSDocument2."Entry No.");
        MSDSDispatch.FindFirst();
        MSDSDispatch.Status := MSDSDispatch.Status::Failed;
        MSDSDispatch.Modify();

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V3', MSDSDocument3);

        MSDSDispatch.Get(MSDSDispatch."Entry No.");
        Assert.AreEqual(MSDSDispatch.Status::Skipped, MSDSDispatch.Status, 'Failed update for superseded V2 must become Skipped.');

        MSDSDispatch.Reset();
        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", MSDSDocument3."Entry No.");
        Assert.RecordCount(MSDSDispatch, 1);
    end;
}
