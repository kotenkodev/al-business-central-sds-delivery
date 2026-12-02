namespace SdsDelivery.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using SdsDelivery.Delivery;
using SdsDelivery.Documents;
using System.TestLibraries.Utilities;

codeunit 50555 "SDS Test Update"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure ActivateNewVersionCreatesUpdateDeliveries()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDeliveryLine: Record "SDS Delivery Line";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 10, 1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument1);
        SDSDocumentMgt.Activate(SDSDocument1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument2);
        SDSDocument2.Validate("Version No.", 'V2');
        SDSDocument2.Modify();
        SDSDocumentMgt.Activate(SDSDocument2);

        SDSDelivery.SetRange("Customer No.", Customer."No.");
        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        SDSDelivery.SetRange("Trigger Document Entry No.", SDSDocument2."Entry No.");
        Assert.RecordCount(SDSDelivery, 1);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Queued, SDSDelivery.Status, 'Update delivery should start as Queued.');

        SDSDeliveryLine.SetRange("Delivery Entry No.", SDSDelivery."Entry No.");
        Assert.RecordCount(SDSDeliveryLine, 1);
        SDSDeliveryLine.FindFirst();
        Assert.AreEqual(SDSDocument2."Entry No.", SDSDeliveryLine."SDS Document Entry No.", 'Line should point to new SDS version.');
    end;

    [Test]
    procedure FirstActivationCreatesNoUpdateDeliveries()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument);
        SDSDocumentMgt.Activate(SDSDocument);

        SDSDelivery.SetRange("Customer No.", Customer."No.");
        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        Assert.RecordIsEmpty(SDSDelivery);
    end;

    [Test]
    procedure OnlyCustomersFromLast12MonthsGetUpdate()
    var
        OldCustomer: Record Customer;
        RecentCustomer: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(OldCustomer, true, 'old@example.com', LangCode);
        SDSTestLibrary.CreateCustomer(RecentCustomer, true, 'recent@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);

        SDSTestLibrary.CreatePostedInvoiceWithDate(OldCustomer."No.", Item."No.", CalcDate('<-13M>', Today()), 1);
        SDSTestLibrary.CreatePostedInvoiceWithDate(RecentCustomer."No.", Item."No.", CalcDate('<-2M>', Today()), 1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument1);
        SDSDocumentMgt.Activate(SDSDocument1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument2);
        SDSDocument2.Validate("Version No.", 'V2');
        SDSDocument2.Modify();
        SDSDocumentMgt.Activate(SDSDocument2);

        SDSDelivery.SetRange("Customer No.", OldCustomer."No.");
        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        Assert.RecordIsEmpty(SDSDelivery);

        SDSDelivery.SetRange("Customer No.", RecentCustomer."No.");
        Assert.RecordCount(SDSDelivery, 1);
    end;

    [Test]
    procedure CustomerWithDeliveryDisabledGetsNoUpdate()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, false, 'disabled@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument1);
        SDSDocumentMgt.Activate(SDSDocument1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument2);
        SDSDocument2.Validate("Version No.", 'V2');
        SDSDocument2.Modify();
        SDSDocumentMgt.Activate(SDSDocument2);

        SDSDelivery.SetRange("Customer No.", Customer."No.");
        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        Assert.RecordIsEmpty(SDSDelivery);
    end;

    [Test]
    procedure MultipleCustomersGetUpdateWithoutEntryNoCollision()
    var
        Customer1: Record Customer;
        Customer2: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer1, true, 'c1@example.com', LangCode);
        SDSTestLibrary.CreateCustomer(Customer2, true, 'c2@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer1."No.", Item."No.", Today() - 5, 1);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer2."No.", Item."No.", Today() - 3, 1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument1);
        SDSDocumentMgt.Activate(SDSDocument1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument2);
        SDSDocument2.Validate("Version No.", 'V2');
        SDSDocument2.Modify();
        SDSDocumentMgt.Activate(SDSDocument2);

        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        SDSDelivery.SetRange("Trigger Document Entry No.", SDSDocument2."Entry No.");
        Assert.RecordCount(SDSDelivery, 2);
    end;

    [Test]
    procedure UpdateOnlySentToCustomersWithMatchingLanguage()
    var
        CustomerLangA: Record Customer;
        CustomerLangB: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangA: Code[10];
        LangB: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangA := SDSTestLibrary.GetTestLanguageCode('SDST');
        LangB := SDSTestLibrary.GetTestLanguageCode('SDS2');
        SDSTestLibrary.CreateCustomer(CustomerLangA, true, 'a@example.com', LangA);
        SDSTestLibrary.CreateCustomer(CustomerLangB, true, 'b@example.com', LangB);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(CustomerLangA."No.", Item."No.", Today() - 5, 1);
        SDSTestLibrary.CreatePostedInvoiceWithDate(CustomerLangB."No.", Item."No.", Today() - 5, 1);

        SDSTestLibrary.CreateDocument(Item."No.", LangA, SDSDocument1);
        SDSDocumentMgt.Activate(SDSDocument1);

        SDSTestLibrary.CreateDocument(Item."No.", LangA, SDSDocument2);
        SDSDocument2.Validate("Version No.", 'V2');
        SDSDocument2.Modify();
        SDSDocumentMgt.Activate(SDSDocument2);

        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        SDSDelivery.SetRange("Trigger Document Entry No.", SDSDocument2."Entry No.");
        SDSDelivery.SetRange("Customer No.", CustomerLangA."No.");
        Assert.RecordCount(SDSDelivery, 1);

        SDSDelivery.SetRange("Customer No.", CustomerLangB."No.");
        Assert.RecordIsEmpty(SDSDelivery);
    end;

    [Test]
    procedure ActivatingNewLanguageSendsUpdateToCustomersWithThatLanguage()
    var
        CustomerChangedToLangB: Record Customer;
        CustomerStayedOnLangA: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocumentLangA: Record "SDS Document";
        SDSDocumentLangB: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangA: Code[10];
        LangB: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangA := SDSTestLibrary.GetTestLanguageCode('SDST');
        LangB := SDSTestLibrary.GetTestLanguageCode('SDS2');
        SDSTestLibrary.CreateCustomer(CustomerChangedToLangB, true, 'changed@example.com', LangA);
        SDSTestLibrary.CreateCustomer(CustomerStayedOnLangA, true, 'stayed@example.com', LangA);
        SDSTestLibrary.CreateSDSItem(Item, true);

        SDSTestLibrary.CreateDocument(Item."No.", LangA, SDSDocumentLangA);
        SDSDocumentMgt.Activate(SDSDocumentLangA);

        SDSTestLibrary.CreatePostedInvoiceWithDate(CustomerChangedToLangB."No.", Item."No.", Today() - 5, 1);
        SDSTestLibrary.CreatePostedInvoiceWithDate(CustomerStayedOnLangA."No.", Item."No.", Today() - 5, 1);

        CustomerChangedToLangB.Validate("Language Code", LangB);
        CustomerChangedToLangB.Modify();

        SDSTestLibrary.CreateDocument(Item."No.", LangB, SDSDocumentLangB);
        SDSDocumentMgt.Activate(SDSDocumentLangB);

        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        SDSDelivery.SetRange("Trigger Document Entry No.", SDSDocumentLangB."Entry No.");
        SDSDelivery.SetRange("Customer No.", CustomerChangedToLangB."No.");
        Assert.RecordCount(SDSDelivery, 1);

        SDSDelivery.SetRange("Customer No.", CustomerStayedOnLangA."No.");
        Assert.RecordIsEmpty(SDSDelivery);
    end;

    [Test]
    procedure ActivatingNewVersionSkipsQueuedUpdatesFromPreviousVersion()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocument3: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument1);
        SDSDocumentMgt.Activate(SDSDocument1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument2);
        SDSDocument2.Validate("Version No.", 'V2');
        SDSDocument2.Modify();
        SDSDocumentMgt.Activate(SDSDocument2);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument3);
        SDSDocument3.Validate("Version No.", 'V3');
        SDSDocument3.Modify();
        SDSDocumentMgt.Activate(SDSDocument3);

        SDSDelivery.SetRange("Customer No.", Customer."No.");
        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        SDSDelivery.SetRange("Trigger Document Entry No.", SDSDocument2."Entry No.");
        Assert.RecordCount(SDSDelivery, 1);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Skipped, SDSDelivery.Status, 'Queued update for superseded V2 must become Skipped.');

        SDSDelivery.SetRange("Trigger Document Entry No.", SDSDocument3."Entry No.");
        Assert.RecordCount(SDSDelivery, 1);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Queued, SDSDelivery.Status, 'New update for V3 must be Queued.');
    end;

    [Test]
    procedure ActivatingNewVersionSupersedesExpiredDocument()
    var
        Item: Record Item;
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateSDSItem(Item, true);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument1);
        SDSDocumentMgt.Activate(SDSDocument1);
        SDSDocument1.Status := SDSDocument1.Status::Expired;
        SDSDocument1.Modify();

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument2);
        SDSDocument2.Validate("Version No.", 'V2');
        SDSDocument2.Modify();
        SDSDocumentMgt.Activate(SDSDocument2);

        SDSDocument1.Get(SDSDocument1."Entry No.");
        Assert.AreEqual(SDSDocument1.Status::Superseded, SDSDocument1.Status, 'Expired document must be marked Superseded when replaced.');
    end;
}
