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
        SDSVersion1: Record "MSDS SDS Version";
        SDSVersion2: Record "MSDS SDS Version";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 10, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSVersion1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSVersion2);

        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersion2."Entry No.");
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'Update dispatch should start as Queued.');

        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(SDSVersion2."Entry No.", MSDSDispatchLine."SDS Version Entry No.", 'Line should point to new MSDS version.');
    end;

    [Test]
    procedure FirstActivationCreatesNoUpdateDispatches()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion: Record "MSDS SDS Version";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSVersion);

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
        SDSVersion1: Record "MSDS SDS Version";
        SDSVersion2: Record "MSDS SDS Version";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(OldCustomer, true, 'old@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
        MSDSTestLibrary.CreateCustomer(RecentCustomer, true, 'recent@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
        MSDSTestLibrary.CreateMSDSItem(Item, true);

        MSDSTestLibrary.CreatePostedInvoiceWithDate(OldCustomer."No.", Item."No.", CalcDate('<-13M>', Today()), 1);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(RecentCustomer."No.", Item."No.", CalcDate('<-2M>', Today()), 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSVersion1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSVersion2);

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
        SDSVersion1: Record "MSDS SDS Version";
        SDSVersion2: Record "MSDS SDS Version";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, false, 'disabled@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSVersion1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSVersion2);

        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure ItemWithoutMSDSRequiredGetsNoUpdate()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion1: Record "MSDS SDS Version";
        SDSVersion2: Record "MSDS SDS Version";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
        MSDSTestLibrary.CreateMSDSItem(Item, false);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSVersion1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSVersion2);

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
        SDSVersion1: Record "MSDS SDS Version";
        SDSVersion2: Record "MSDS SDS Version";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer1, true, 'c1@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
        MSDSTestLibrary.CreateCustomer(Customer2, true, 'c2@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer1."No.", Item."No.", Today() - 5, 1);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer2."No.", Item."No.", Today() - 3, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSVersion1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSVersion2);

        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersion2."Entry No.");
        Assert.RecordCount(MSDSDispatch, 2);
    end;

    [Test]
    procedure UpdateSentByShipToCountryLanguage()
    var
        CustomerShippedToA: Record Customer;
        CustomerShippedToB: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion1: Record "MSDS SDS Version";
        SDSVersion2: Record "MSDS SDS Version";
        LangA: Code[10];
        LangB: Code[10];
        CountryA: Code[10];
        CountryB: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDS2');
        CountryA := MSDSTestLibrary.GetTestCountryCode(LangA);
        CountryB := MSDSTestLibrary.GetTestCountryCode(LangB);
        MSDSTestLibrary.CreateCustomer(CustomerShippedToA, true, 'a@example.com', CountryA);
        MSDSTestLibrary.CreateCustomer(CustomerShippedToB, true, 'b@example.com', CountryA);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithCountries(CustomerShippedToA."No.", Item."No.", Today() - 5, 1, CountryA, CountryA);
        MSDSTestLibrary.CreatePostedInvoiceWithCountries(CustomerShippedToB."No.", Item."No.", Today() - 5, 1, CountryB, CountryA);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', SDSVersion1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V2', SDSVersion2);

        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersion2."Entry No.");
        MSDSDispatch.SetRange("Customer No.", CustomerShippedToA."No.");
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(CountryA, MSDSDispatch."Country/Region Code", 'Update should store the country of delivery.');
        Assert.AreEqual(LangA, MSDSDispatch."Language Code", 'Update should use the language of the new document.');

        MSDSDispatch.SetRange("Customer No.", CustomerShippedToB."No.");
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure ActivatingNewLanguageSendsUpdateToCustomersShippedToThatCountry()
    var
        CustomerShippedToA: Record Customer;
        CustomerShippedToB: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersionLangA: Record "MSDS SDS Version";
        SDSVersionLangB: Record "MSDS SDS Version";
        LangA: Code[10];
        LangB: Code[10];
        CountryA: Code[10];
        CountryB: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDS2');
        CountryA := MSDSTestLibrary.GetTestCountryCode(LangA);
        CountryB := MSDSTestLibrary.GetTestCountryCode(LangB);
        MSDSTestLibrary.CreateCustomer(CustomerShippedToA, true, 'a@example.com', CountryA);
        MSDSTestLibrary.CreateCustomer(CustomerShippedToB, true, 'b@example.com', CountryA);
        MSDSTestLibrary.CreateMSDSItem(Item, true);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', SDSVersionLangA);

        MSDSTestLibrary.CreatePostedInvoiceWithCountries(CustomerShippedToA."No.", Item."No.", Today() - 5, 1, CountryA, CountryA);
        MSDSTestLibrary.CreatePostedInvoiceWithCountries(CustomerShippedToB."No.", Item."No.", Today() - 5, 1, CountryB, CountryA);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangB, 'V1', SDSVersionLangB);

        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersionLangB."Entry No.");
        MSDSDispatch.SetRange("Customer No.", CustomerShippedToB."No.");
        Assert.RecordCount(MSDSDispatch, 1);

        MSDSDispatch.SetRange("Customer No.", CustomerShippedToA."No.");
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure UpdateForEachSuppliedCountryLanguage()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersionA1: Record "MSDS SDS Version";
        SDSVersionA2: Record "MSDS SDS Version";
        SDSVersionB1: Record "MSDS SDS Version";
        SDSVersionB2: Record "MSDS SDS Version";
        LangA: Code[10];
        LangB: Code[10];
        CountryA: Code[10];
        CountryB: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDS2');
        CountryA := MSDSTestLibrary.GetTestCountryCode(LangA);
        CountryB := MSDSTestLibrary.GetTestCountryCode(LangB);
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', CountryA);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', SDSVersionA1);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangB, 'V1', SDSVersionB1);
        MSDSTestLibrary.CreatePostedInvoiceWithCountries(Customer."No.", Item."No.", Today() - 10, 1, CountryA, CountryA);
        MSDSTestLibrary.CreatePostedInvoiceWithCountries(Customer."No.", Item."No.", Today() - 5, 1, CountryB, CountryA);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V2', SDSVersionA2);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangB, 'V2', SDSVersionB2);

        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersionA2."Entry No.");
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(CountryA, MSDSDispatch."Country/Region Code", 'Update in language A should be for country A.');

        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersionB2."Entry No.");
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(CountryB, MSDSDispatch."Country/Region Code", 'Update in language B should be for country B.');
    end;

    [Test]
    procedure ActivatingNewVersionSkipsQueuedUpdatesFromPreviousVersion()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion1: Record "MSDS SDS Version";
        SDSVersion2: Record "MSDS SDS Version";
        SDSVersion3: Record "MSDS SDS Version";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSVersion1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSVersion2);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V3', SDSVersion3);

        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersion2."Entry No.");
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Skipped, MSDSDispatch.Status, 'Queued update for superseded V2 must become Skipped.');

        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersion3."Entry No.");
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'New update for V3 must be Queued.');
    end;

    [Test]
    procedure ActivatingNewVersionSupersedesExpiredDocument()
    var
        Item: Record Item;
        SDSVersion1: Record "MSDS SDS Version";
        SDSVersion2: Record "MSDS SDS Version";
        LangCode: Code[10];
    begin
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateMSDSItem(Item, true);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSVersion1);
        SDSVersion1.Status := SDSVersion1.Status::Expired;
        SDSVersion1.Modify();

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSVersion2);

        SDSVersion1.Get(SDSVersion1."Entry No.");
        Assert.AreEqual(SDSVersion1.Status::Superseded, SDSVersion1.Status, 'Expired document must be marked Superseded when replaced.');
    end;

    [Test]
    procedure ActivatingNewVersionSkipsFailedUpdatesFromPreviousVersion()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion1: Record "MSDS SDS Version";
        SDSVersion2: Record "MSDS SDS Version";
        SDSVersion3: Record "MSDS SDS Version";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSVersion1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSVersion2);

        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersion2."Entry No.");
        MSDSDispatch.FindFirst();
        MSDSDispatch.Status := MSDSDispatch.Status::Failed;
        MSDSDispatch.Modify();

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V3', SDSVersion3);

        MSDSDispatch.Get(MSDSDispatch."Entry No.");
        Assert.AreEqual(MSDSDispatch.Status::Skipped, MSDSDispatch.Status, 'Failed update for superseded V2 must become Skipped.');

        MSDSDispatch.Reset();
        MSDSDispatch.SetRange("Customer No.", Customer."No.");
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersion3."Entry No.");
        Assert.RecordCount(MSDSDispatch, 1);
    end;
}
