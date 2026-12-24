namespace MsdsDispatch.Test.Tests;

using Microsoft.Foundation.Address;
using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using MsdsDispatch.Documents;
using MsdsDispatch.Setup;
using System.Globalization;
using System.Utilities;

codeunit 50550 "MSDS Test Library"
{
    var
        DefaultTestLanguageTok: Label 'MSDST', Locked = true;

    procedure CreateItem(var Item: Record Item)
    begin
        Item.Init();
        Item."No." := NewCode();
        Item.Insert();
    end;

    procedure GetTestLanguageCode(): Code[10]
    begin
        exit(GetTestLanguageCode(DefaultTestLanguageTok));
    end;

    procedure GetTestLanguageCode(LanguageCode: Code[10]): Code[10]
    var
        Language: Record Language;
    begin
        if not Language.Get(LanguageCode) then begin
            Language.Code := LanguageCode;
            Language.Name := 'MSDS Test Language';
            Language.Insert();
        end;
        exit(Language.Code);
    end;

    procedure GetTestCountryCode(LanguageCode: Code[10]): Code[10]
    begin
        exit(GetTestCountryCode(LanguageCode, LanguageCode));
    end;

    procedure GetTestCountryCode(CountryCode: Code[10]; LanguageCode: Code[10]): Code[10]
    var
        CountryRegion: Record "Country/Region";
    begin
        if not CountryRegion.Get(CountryCode) then begin
            CountryRegion.Init();
            CountryRegion.Code := CountryCode;
            CountryRegion.Name := 'MSDS Test Country';
            CountryRegion.Insert();
        end;
        if CountryRegion."MSDS Language Code" <> LanguageCode then begin
            CountryRegion."MSDS Language Code" := LanguageCode;
            CountryRegion.Modify();
        end;
        exit(CountryRegion.Code);
    end;

    procedure CreateDocument(ItemNo: Code[20]; LanguageCode: Code[10]; var MSDSDocument: Record "MSDS Document")
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ResetSetupToDefaults();
        CreateDocumentWithoutFile(ItemNo, LanguageCode, MSDSDocument);

        BuildTextStream('%PDF-1.4 dummy', TempBlob, InStr);
        MSDSDocumentMgt.SaveFile(MSDSDocument, 'dummy.pdf', InStr);
    end;

    procedure CreateActiveDocument(ItemNo: Code[20]; LanguageCode: Code[10]; VersionNo: Code[20]; var MSDSDocument: Record "MSDS Document")
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        CreateDocument(ItemNo, LanguageCode, MSDSDocument);
        if MSDSDocument."Version No." <> VersionNo then begin
            MSDSDocument.Validate("Version No.", VersionNo);
            MSDSDocument.Modify();
        end;
        MSDSDocumentMgt.Activate(MSDSDocument);
    end;

    procedure ResetSetupToDefaults()
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        MSDSSetup.Enabled := true;
        MSDSSetup."Storage Type" := MSDSSetup."Storage Type"::Blob;
        MSDSSetup.Modify();
    end;

    procedure CreateDocumentWithoutFile(ItemNo: Code[20]; LanguageCode: Code[10]; var MSDSDocument: Record "MSDS Document")
    begin
        Clear(MSDSDocument);
        MSDSDocument.Init();
        MSDSDocument.Validate("Item No.", ItemNo);
        MSDSDocument.Validate("Language Code", LanguageCode);
        MSDSDocument.Validate("Version No.", 'V1');
        MSDSDocument.Validate("Revision Date", Today());
        MSDSDocument.Insert(true);
    end;

    procedure BuildTextStream(ContentText: Text; var TempBlob: Codeunit "Temp Blob"; var InStr: InStream)
    var
        OutStr: OutStream;
    begin
        Clear(TempBlob);
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(ContentText);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);
    end;

    procedure CreateCustomer(var Customer: Record Customer; DispatchEnabled: Boolean; Email: Text[80]; CountryCode: Code[10])
    begin
        Customer.Init();
        Customer."No." := NewCode();
        Customer.Name := 'MSDS Test Customer';
        Customer."E-Mail" := Email;
        Customer."Country/Region Code" := CountryCode;
        Customer.Validate("MSDS Dispatch Enabled", DispatchEnabled);
        Customer.Insert();
    end;

    procedure CreateMSDSItem(var Item: Record Item; MSDSRequired: Boolean)
    begin
        CreateItem(Item);
        Item.Validate("MSDS Required", MSDSRequired);
        Item.Modify();
    end;

    procedure CreatePostedInvoice(CustomerNo: Code[20]; ItemNo: Code[20]; LineCount: Integer): Code[20]
    begin
        exit(CreatePostedInvoiceWithDate(CustomerNo, ItemNo, Today(), LineCount));
    end;

    procedure CreatePostedInvoiceWithDate(CustomerNo: Code[20]; ItemNo: Code[20]; PostingDate: Date; LineCount: Integer): Code[20]
    var
        Customer: Record Customer;
    begin
        // Like posting in BC: both document countries come from the customer.
        Customer.Get(CustomerNo);
        exit(CreatePostedInvoiceWithCountries(CustomerNo, ItemNo, PostingDate, LineCount, Customer."Country/Region Code", Customer."Country/Region Code"));
    end;

    procedure CreatePostedInvoiceWithCountries(CustomerNo: Code[20]; ItemNo: Code[20]; PostingDate: Date; LineCount: Integer; ShipToCountryCode: Code[10]; SellToCountryCode: Code[10]): Code[20]
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SalesInvoiceLine: Record "Sales Invoice Line";
        i: Integer;
    begin
        SalesInvoiceHeader.Init();
        SalesInvoiceHeader."No." := NewCode();
        SalesInvoiceHeader."Sell-to Customer No." := CustomerNo;
        SalesInvoiceHeader."Posting Date" := PostingDate;
        SalesInvoiceHeader."Ship-to Country/Region Code" := ShipToCountryCode;
        SalesInvoiceHeader."Sell-to Country/Region Code" := SellToCountryCode;
        SalesInvoiceHeader.Insert();

        for i := 1 to LineCount do begin
            SalesInvoiceLine.Init();
            SalesInvoiceLine."Document No." := SalesInvoiceHeader."No.";
            SalesInvoiceLine."Line No." := i * 10000;
            SalesInvoiceLine."Sell-to Customer No." := CustomerNo;
            SalesInvoiceLine."Posting Date" := PostingDate;
            SalesInvoiceLine.Type := SalesInvoiceLine.Type::Item;
            SalesInvoiceLine."No." := ItemNo;
            SalesInvoiceLine.Quantity := 1;
            SalesInvoiceLine.Insert();
        end;

        exit(SalesInvoiceHeader."No.");
    end;

    procedure EnsureMSDSEnabled()
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then begin
            MSDSSetup.Enabled := true;
            MSDSSetup.Modify();
        end;
    end;

    procedure PrepareDispatchScenario(DispatchEnabled: Boolean; Email: Text[80]; MSDSRequired: Boolean; ActivateDoc: Boolean; LineCount: Integer; var Item: Record Item; var MSDSDocument: Record "MSDS Document"): Code[20]
    var
        Customer: Record Customer;
        LangCode: Code[10];
    begin
        EnsureMSDSEnabled();
        LangCode := GetTestLanguageCode();
        CreateCustomer(Customer, DispatchEnabled, Email, GetTestCountryCode(LangCode));
        CreateMSDSItem(Item, MSDSRequired);
        if ActivateDoc then
            CreateActiveDocument(Item."No.", LangCode, 'V1', MSDSDocument);
        exit(CreatePostedInvoice(Customer."No.", Item."No.", LineCount));
    end;

    local procedure NewCode(): Code[20]
    begin
        exit(CopyStr(DelChr(Format(CreateGuid()), '=', '{}-'), 1, 20));
    end;
}
