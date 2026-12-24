namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50563 "MSDS Test Language"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure LanguageTakenFromShipToCountry()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        DocA: Record "MSDS SDS Version";
        DocB: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        LangA: Code[10];
        LangB: Code[10];
        CountryA: Code[10];
        CountryB: Code[10];
        InvNo: Code[20];
    begin
        PrepareTwoLanguages(LangA, LangB, CountryA, CountryB);
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', CountryA);
        CreateItemWithDocuments(Item, LangA, LangB, DocA, DocB);
        InvNo := MSDSTestLibrary.CreatePostedInvoiceWithCountries(Customer."No.", Item."No.", Today(), 1, CountryB, CountryA);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        FindInvoiceDispatch(InvNo, MSDSDispatch);
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'Dispatch should be Queued.');
        Assert.AreEqual(CountryB, MSDSDispatch."Country/Region Code", 'Dispatch should store the ship-to country.');
        Assert.AreEqual(LangB, MSDSDispatch."Language Code", 'Language should come from the ship-to country.');

        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(DocB."Entry No.", MSDSDispatchLine."SDS Version Entry No.", 'Line should use the MSDS in the ship-to country language.');
    end;

    [Test]
    procedure BlankShipToUsesSellToCountry()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        DocA: Record "MSDS SDS Version";
        DocB: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        LangA: Code[10];
        LangB: Code[10];
        CountryA: Code[10];
        CountryB: Code[10];
        InvNo: Code[20];
    begin
        PrepareTwoLanguages(LangA, LangB, CountryA, CountryB);
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', CountryA);
        CreateItemWithDocuments(Item, LangA, LangB, DocA, DocB);
        InvNo := MSDSTestLibrary.CreatePostedInvoiceWithCountries(Customer."No.", Item."No.", Today(), 1, '', CountryB);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        FindInvoiceDispatch(InvNo, MSDSDispatch);
        Assert.AreEqual(CountryB, MSDSDispatch."Country/Region Code", 'Blank ship-to country should fall back to the sell-to country.');
        Assert.AreEqual(LangB, MSDSDispatch."Language Code", 'Language should come from the sell-to country.');
    end;

    [Test]
    procedure BlankShipToAndSellToUsesCustomerCountry()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        DocA: Record "MSDS SDS Version";
        DocB: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        LangA: Code[10];
        LangB: Code[10];
        CountryA: Code[10];
        CountryB: Code[10];
        InvNo: Code[20];
    begin
        PrepareTwoLanguages(LangA, LangB, CountryA, CountryB);
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', CountryA);
        CreateItemWithDocuments(Item, LangA, LangB, DocA, DocB);
        InvNo := MSDSTestLibrary.CreatePostedInvoiceWithCountries(Customer."No.", Item."No.", Today(), 1, '', '');

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        FindInvoiceDispatch(InvNo, MSDSDispatch);
        Assert.AreEqual(CountryA, MSDSDispatch."Country/Region Code", 'Blank document countries should fall back to the customer country.');
        Assert.AreEqual(LangA, MSDSDispatch."Language Code", 'Language should come from the customer country.');
    end;

    [Test]
    procedure NoCountryMarksDispatchFailed()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        DocA: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', '');
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', DocA);
        InvNo := MSDSTestLibrary.CreatePostedInvoiceWithCountries(Customer."No.", Item."No.", Today(), 1, '', '');

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        FindInvoiceDispatch(InvNo, MSDSDispatch);
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Dispatch should be Failed without a country.');
        Assert.AreEqual('', MSDSDispatch."Language Code", 'Language should stay blank without a country.');
        Assert.IsTrue(MSDSDispatch."Error Text".Contains('No country of delivery'), 'Error Text should explain the missing country.');
    end;

    [Test]
    procedure CountryWithoutLanguageMarksDispatchFailed()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        DocA: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        CountryNoLang: Code[10];
        InvNo: Code[20];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        CountryNoLang := MSDSTestLibrary.GetTestCountryCode('MSDSNOLANG', '');
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', CountryNoLang);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', DocA);
        InvNo := MSDSTestLibrary.CreatePostedInvoice(Customer."No.", Item."No.", 1);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        FindInvoiceDispatch(InvNo, MSDSDispatch);
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Dispatch should be Failed when the country has no MSDS language.');
        Assert.AreEqual(CountryNoLang, MSDSDispatch."Country/Region Code", 'Dispatch should store the country.');
        Assert.IsTrue(MSDSDispatch."Error Text".Contains('No MSDS language for country ' + CountryNoLang), 'Error Text should name the country without a language.');
        Assert.IsFalse(MSDSDispatch."Error Text".Contains('Missing MSDS'), 'Error Text should not list items when the language is unknown.');
    end;

    [Test]
    procedure NoMSDSInCountryLanguageDoesNotFallBack()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        DocA: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        LangA: Code[10];
        LangB: Code[10];
        CountryA: Code[10];
        CountryB: Code[10];
        InvNo: Code[20];
    begin
        PrepareTwoLanguages(LangA, LangB, CountryA, CountryB);
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', CountryB);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', DocA);
        InvNo := MSDSTestLibrary.CreatePostedInvoice(Customer."No.", Item."No.", 1);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        FindInvoiceDispatch(InvNo, MSDSDispatch);
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Dispatch should be Failed when there is no MSDS in the country language.');
        Assert.IsTrue(MSDSDispatch."Error Text".Contains('Missing MSDS'), 'Error Text should list the item without MSDS.');

        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(MSDSDispatchLine."Line Status"::Missing, MSDSDispatchLine."Line Status", 'The MSDS in another language must not be used.');
    end;

    [Test]
    procedure CustomerLanguageCodeIsIgnored()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        DocA: Record "MSDS SDS Version";
        DocB: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        LangA: Code[10];
        LangB: Code[10];
        CountryA: Code[10];
        CountryB: Code[10];
        InvNo: Code[20];
    begin
        PrepareTwoLanguages(LangA, LangB, CountryA, CountryB);
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', CountryA);
        Customer."Language Code" := LangB;
        Customer.Modify();
        CreateItemWithDocuments(Item, LangA, LangB, DocA, DocB);
        InvNo := MSDSTestLibrary.CreatePostedInvoice(Customer."No.", Item."No.", 1);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        FindInvoiceDispatch(InvNo, MSDSDispatch);
        Assert.AreEqual(LangA, MSDSDispatch."Language Code", 'The customer language must not override the country language.');
    end;

    [Test]
    procedure RetryAfterSettingCountryLanguageQueuesDispatch()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        DocA: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        LangA: Code[10];
        CountryCode: Code[10];
        InvNo: Code[20];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        CountryCode := MSDSTestLibrary.GetTestCountryCode('MSDSRETRY', '');
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', CountryCode);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', DocA);
        InvNo := MSDSTestLibrary.CreatePostedInvoice(Customer."No.", Item."No.", 1);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        FindInvoiceDispatch(InvNo, MSDSDispatch);
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Dispatch should be Failed before the country has a language.');

        MSDSTestLibrary.GetTestCountryCode(CountryCode, LangA);
        MSDSDispatchMgt.RetryDispatch(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'Retry should queue the dispatch once the country has a language.');
        Assert.AreEqual(LangA, MSDSDispatch."Language Code", 'Retry should resolve the language again.');
        Assert.AreEqual('', MSDSDispatch."Error Text", 'Error Text should be cleared.');
    end;

    local procedure PrepareTwoLanguages(var LangA: Code[10]; var LangB: Code[10]; var CountryA: Code[10]; var CountryB: Code[10])
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDST2');
        CountryA := MSDSTestLibrary.GetTestCountryCode(LangA);
        CountryB := MSDSTestLibrary.GetTestCountryCode(LangB);
    end;

    local procedure CreateItemWithDocuments(var Item: Record Item; LangA: Code[10]; LangB: Code[10]; var DocA: Record "MSDS SDS Version"; var DocB: Record "MSDS SDS Version")
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', DocA);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangB, 'V1', DocB);
    end;

    local procedure FindInvoiceDispatch(InvNo: Code[20]; var MSDSDispatch: Record "MSDS Dispatch")
    begin
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
    end;
}
