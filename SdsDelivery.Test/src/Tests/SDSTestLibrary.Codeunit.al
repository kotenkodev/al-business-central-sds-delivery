namespace SdsDelivery.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using SdsDelivery.Documents;
using SdsDelivery.Setup;
using System.Globalization;
using System.Utilities;

codeunit 50550 "SDS Test Library"
{
    procedure CreateItem(var Item: Record Item)
    begin
        Item.Init();
        Item."No." := CopyStr(DelChr(Format(CreateGuid()), '=', '{}-'), 1, 20);
        Item.Insert();
    end;

    procedure GetTestLanguageCode(): Code[10]
    var
        Language: Record Language;
    begin
        if not Language.Get('SDST') then begin
            Language.Code := 'SDST';
            Language.Name := 'SDS Test Language';
            Language.Insert();
        end;
        exit(Language.Code);
    end;

    procedure GetTestLanguageCode(LanguageCode: Code[10]): Code[10]
    var
        Language: Record Language;
    begin
        if not Language.Get(LanguageCode) then begin
            Language.Code := LanguageCode;
            Language.Name := 'SDS Test Language';
            Language.Insert();
        end;
        exit(Language.Code);
    end;

    procedure CreateDocument(ItemNo: Code[20]; LanguageCode: Code[10]; var SDSDocument: Record "SDS Document")
    var
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ResetSetupToDefaults();
        Clear(SDSDocument);
        SDSDocument.Init();
        SDSDocument.Validate("Item No.", ItemNo);
        SDSDocument.Validate("Language Code", LanguageCode);
        SDSDocument.Validate("Version No.", 'V1');
        SDSDocument.Insert(true);

        BuildTextStream('%PDF-1.4 dummy', TempBlob, InStr);
        SDSDocumentMgt.SaveFile(SDSDocument, 'dummy.pdf', InStr);
    end;

    procedure ResetSetupToDefaults()
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
        SDSSetup.Enabled := true;
        SDSSetup."Storage Type" := SDSSetup."Storage Type"::Blob;
        SDSSetup.Modify();
    end;

    procedure CreateDocumentWithoutFile(ItemNo: Code[20]; LanguageCode: Code[10]; var SDSDocument: Record "SDS Document")
    begin
        Clear(SDSDocument);
        SDSDocument.Init();
        SDSDocument.Validate("Item No.", ItemNo);
        SDSDocument.Validate("Language Code", LanguageCode);
        SDSDocument.Validate("Version No.", 'V1');
        SDSDocument.Insert(true);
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

    procedure CreateCustomer(var Customer: Record Customer; DeliveryEnabled: Boolean; Email: Text[80]; LanguageCode: Code[10])
    begin
        Customer.Init();
        Customer."No." := CopyStr(DelChr(Format(CreateGuid()), '=', '{}-'), 1, 20);
        Customer.Name := 'SDS Test Customer';
        Customer.Validate("SDS Recipient Email", Email);
        Customer.Validate("Language Code", LanguageCode);
        Customer.Validate("SDS Delivery Enabled", DeliveryEnabled);
        Customer.Insert();
    end;

    procedure CreateSDSItem(var Item: Record Item; SDSRequired: Boolean)
    begin
        CreateItem(Item);
        Item.Validate("SDS Required", SDSRequired);
        Item.Modify();
    end;

    procedure CreatePostedInvoice(CustomerNo: Code[20]; ItemNo: Code[20]; LineCount: Integer): Code[20]
    begin
        exit(CreatePostedInvoiceWithDate(CustomerNo, ItemNo, Today(), LineCount));
    end;

    procedure CreatePostedInvoiceWithDate(CustomerNo: Code[20]; ItemNo: Code[20]; PostingDate: Date; LineCount: Integer): Code[20]
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SalesInvoiceLine: Record "Sales Invoice Line";
        i: Integer;
    begin
        SalesInvoiceHeader.Init();
        SalesInvoiceHeader."No." := CopyStr(DelChr(Format(CreateGuid()), '=', '{}-'), 1, 20);
        SalesInvoiceHeader."Sell-to Customer No." := CustomerNo;
        SalesInvoiceHeader."Posting Date" := PostingDate;
        SalesInvoiceHeader.Insert();

        for i := 1 to LineCount do begin
            SalesInvoiceLine.Init();
            SalesInvoiceLine."Document No." := SalesInvoiceHeader."No.";
            SalesInvoiceLine."Line No." := i * 10000;
            SalesInvoiceLine."Sell-to Customer No." := CustomerNo;
            SalesInvoiceLine."Posting Date" := PostingDate;
            SalesInvoiceLine.Type := SalesInvoiceLine.Type::Item;
            SalesInvoiceLine."No." := ItemNo;
            SalesInvoiceLine.Insert();
        end;

        exit(SalesInvoiceHeader."No.");
    end;

    procedure EnsureSDSEnabled()
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
        if not SDSSetup.Enabled then begin
            SDSSetup.Enabled := true;
            SDSSetup.Modify();
        end;
    end;

    procedure PrepareDeliveryScenario(DeliveryEnabled: Boolean; Email: Text[80]; SDSRequired: Boolean; ActivateDoc: Boolean; LineCount: Integer; var Item: Record Item; var SDSDocument: Record "SDS Document"): Code[20]
    var
        Customer: Record Customer;
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        EnsureSDSEnabled();
        LangCode := GetTestLanguageCode();
        CreateCustomer(Customer, DeliveryEnabled, Email, LangCode);
        CreateSDSItem(Item, SDSRequired);
        if ActivateDoc then begin
            CreateDocument(Item."No.", LangCode, SDSDocument);
            SDSDocumentMgt.Activate(SDSDocument);
        end;
        exit(CreatePostedInvoice(Customer."No.", Item."No.", LineCount));
    end;

}
