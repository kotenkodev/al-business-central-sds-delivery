namespace SdsDelivery.Test.Demo;

using Microsoft.Finance.GeneralLedger.Account;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Finance.VAT.Setup;
using Microsoft.Foundation.NoSeries;
using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Setup;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Microsoft.Sales.Receivables;
using Microsoft.Sales.Setup;
using SdsDelivery.Documents;
using SdsDelivery.Setup;
using System.Globalization;
using System.Utilities;

codeunit 50561 "SDS Demo Data"
{
    Access = Public;

    var
        DemoSeededMsg: Label 'Demo data seeded: %1 languages, %2 items, %3 customers, %4 SDS docs, %5 draft invoices.', Comment = '%1=Languages, %2=Items, %3=Customers, %4=SDS Documents, %5=Invoices';
        DemoClearedMsg: Label 'Demo data cleared.';

    procedure SeedAll(): Text
    var
        LangCount: Integer;
        ItemCount: Integer;
        CustCount: Integer;
        DocCount: Integer;
        InvCount: Integer;
    begin
        EnsureUnitOfMeasure('PCS', 'Pieces');
        EnsurePostingSetup();
        EnsureSDSSetup();
        LangCount := SeedLanguages();
        ItemCount := SeedItems();
        CustCount := SeedCustomers();
        DocCount := SeedSDSDocuments();
        InvCount := SeedDraftInvoices();
        exit(StrSubstNo(DemoSeededMsg, LangCount, ItemCount, CustCount, DocCount, InvCount));
    end;

    procedure ClearDemoData(): Text
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
        Customer: Record Customer;
        Item: Record Item;
        ItemLedgerEntry: Record "Item Ledger Entry";
        SalesHeader: Record "Sales Header";
        SDSDocument: Record "SDS Document";
    begin
        SalesHeader.SetRange("Document Type", SalesHeader."Document Type"::Invoice);
        SalesHeader.SetFilter("No.", 'SDS-DEMO-*');
        SalesHeader.DeleteAll(true);

        SDSDocument.SetFilter("Item No.", 'CHEM-*|NONCHEM-*');
        SDSDocument.SetRange(Status, SDSDocument.Status::Draft);
        SDSDocument.DeleteAll(true);

        Item.SetFilter("No.", 'CHEM-*|NONCHEM-*');
        if Item.FindSet(true) then
            repeat
                ItemLedgerEntry.SetRange("Item No.", Item."No.");
                if ItemLedgerEntry.IsEmpty() then
                    Item.Delete(true);
            until Item.Next() = 0;

        Customer.SetFilter("No.", 'CUST-*');
        if Customer.FindSet(true) then
            repeat
                CustLedgerEntry.SetRange("Customer No.", Customer."No.");
                if CustLedgerEntry.IsEmpty() then
                    Customer.Delete(true);
            until Customer.Next() = 0;

        exit(DemoClearedMsg);
    end;

    procedure DownloadSamplePdf(Title: Text; VersionNo: Code[20])
    var
        TempBlob: Codeunit "Temp Blob";
        FileName: Text;
        InStr: InStream;
    begin
        BuildMinimalPdf(Title, VersionNo, TempBlob);
        TempBlob.CreateInStream(InStr);
        FileName := Title + '_' + VersionNo + '.pdf';
        DownloadFromStream(InStr, 'Download Sample SDS PDF', '', 'PDF Files (*.pdf)|*.pdf', FileName);
    end;

    procedure BuildMinimalPdf(Title: Text; VersionNo: Code[20]; var TempBlob: Codeunit "Temp Blob")
    var
        LF: Char;
        OutStr: OutStream;
        PdfText: Text;
    begin
        LF := 10;
        PdfText :=
            '%PDF-1.4' + LF +
            '1 0 obj<< /Type /Catalog /Pages 2 0 R >>endobj' + LF +
            '2 0 obj<< /Type /Pages /Kids [3 0 R] /Count 1 >>endobj' + LF +
            '3 0 obj<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>endobj' + LF +
            '4 0 obj<< /Length 88 >>stream' + LF +
            'BT /F1 14 Tf 72 720 Td (SDS Demo: ' + SanitizePdfText(Title) + ' v' + SanitizePdfText(VersionNo) + ') Tj ET' + LF +
            'endstream endobj' + LF +
            '5 0 obj<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>endobj' + LF +
            'xref' + LF +
            '0 6' + LF +
            '0000000000 65535 f ' + LF +
            'trailer<< /Size 6 /Root 1 0 R >>' + LF +
            'startxref' + LF +
            '0' + LF +
            '%%EOF';

        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(PdfText);
    end;

    local procedure SanitizePdfText(Input: Text): Text
    begin
        exit(Input.Replace('(', '[').Replace(')', ']').Replace('\', '/'));
    end;

    local procedure EnsureSDSSetup()
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
        if SDSSetup."Default Language Code" = '' then begin
            SDSSetup."Default Language Code" := 'ENU';
            SDSSetup.Modify();
        end;
    end;

    local procedure EnsurePostingSetup()
    var
        CustPostingGroup: Record "Customer Posting Group";
        GenBusPostingGroup: Record "Gen. Business Posting Group";
        GenProdPostingGroup: Record "Gen. Product Posting Group";
        GeneralLedgerSetup: Record "General Ledger Setup";
        GeneralPostingSetup: Record "General Posting Setup";
        InvPostingGroup: Record "Inventory Posting Group";
        InventorySetup: Record "Inventory Setup";
        NoSeries: Record "No. Series";
        NoSeriesLine: Record "No. Series Line";
        SalesReceivablesSetup: Record "Sales & Receivables Setup";
        VATBusPostingGroup: Record "VAT Business Posting Group";
        VATPostingSetup: Record "VAT Posting Setup";
        VATProdPostingGroup: Record "VAT Product Posting Group";
        DemoCodeTok: Code[20];
        GLAccNo: Code[20];
    begin
        DemoCodeTok := 'SDS-DEMO';
        GLAccNo := EnsureGLAccount('99100', 'SDS Demo Revenue/AR');

        if not GeneralLedgerSetup.Get() then begin
            GeneralLedgerSetup.Init();
            GeneralLedgerSetup.Insert(true);
        end;

        if not InventorySetup.Get() then begin
            InventorySetup.Init();
            InventorySetup.Insert(true);
        end;

        if not GenBusPostingGroup.Get(DemoCodeTok) then begin
            GenBusPostingGroup.Init();
            GenBusPostingGroup.Code := DemoCodeTok;
            GenBusPostingGroup.Description := 'SDS Demo Gen. Bus.';
            GenBusPostingGroup.Insert(true);
        end;

        if not GenProdPostingGroup.Get(DemoCodeTok) then begin
            GenProdPostingGroup.Init();
            GenProdPostingGroup.Code := DemoCodeTok;
            GenProdPostingGroup.Description := 'SDS Demo Gen. Prod.';
            GenProdPostingGroup.Insert(true);
        end;

        if not GeneralPostingSetup.Get(DemoCodeTok, DemoCodeTok) then begin
            GeneralPostingSetup.Init();
            GeneralPostingSetup."Gen. Bus. Posting Group" := DemoCodeTok;
            GeneralPostingSetup."Gen. Prod. Posting Group" := DemoCodeTok;
            GeneralPostingSetup."Sales Account" := GLAccNo;
            GeneralPostingSetup."COGS Account" := GLAccNo;
            GeneralPostingSetup."Inventory Adjmt. Account" := GLAccNo;
            GeneralPostingSetup.Insert(true);
        end;

        if not CustPostingGroup.Get(DemoCodeTok) then begin
            CustPostingGroup.Init();
            CustPostingGroup.Code := DemoCodeTok;
            CustPostingGroup.Description := 'SDS Demo Customer Posting';
            CustPostingGroup."Receivables Account" := GLAccNo;
            CustPostingGroup.Insert(true);
        end;

        if not InvPostingGroup.Get(DemoCodeTok) then begin
            InvPostingGroup.Init();
            InvPostingGroup.Code := DemoCodeTok;
            InvPostingGroup.Description := 'SDS Demo Inventory';
            InvPostingGroup.Insert(true);
        end;

        if not VATBusPostingGroup.Get(DemoCodeTok) then begin
            VATBusPostingGroup.Init();
            VATBusPostingGroup.Code := DemoCodeTok;
            VATBusPostingGroup.Description := 'SDS Demo VAT Bus.';
            VATBusPostingGroup.Insert(true);
        end;

        if not VATProdPostingGroup.Get(DemoCodeTok) then begin
            VATProdPostingGroup.Init();
            VATProdPostingGroup.Code := DemoCodeTok;
            VATProdPostingGroup.Description := 'SDS Demo VAT Prod.';
            VATProdPostingGroup.Insert(true);
        end;

        if not VATPostingSetup.Get(DemoCodeTok, DemoCodeTok) then begin
            VATPostingSetup.Init();
            VATPostingSetup."VAT Bus. Posting Group" := DemoCodeTok;
            VATPostingSetup."VAT Prod. Posting Group" := DemoCodeTok;
            VATPostingSetup."VAT %" := 0;
            VATPostingSetup."VAT Calculation Type" := VATPostingSetup."VAT Calculation Type"::"Normal VAT";
            VATPostingSetup.Insert(true);
        end;

        if not NoSeries.Get(DemoCodeTok) then begin
            NoSeries.Init();
            NoSeries.Code := DemoCodeTok;
            NoSeries.Description := 'SDS Demo Posted Invoices';
            NoSeries."Default Nos." := true;
            NoSeries."Manual Nos." := true;
            NoSeries.Insert(true);

            NoSeriesLine.Init();
            NoSeriesLine."Series Code" := DemoCodeTok;
            NoSeriesLine."Line No." := 10000;
            NoSeriesLine."Starting No." := 'SDS-PINV-0001';
            NoSeriesLine."Ending No." := 'SDS-PINV-9999';
            NoSeriesLine.Insert(true);
        end;

        if not SalesReceivablesSetup.Get() then begin
            SalesReceivablesSetup.Init();
            SalesReceivablesSetup.Insert(true);
        end;
        if SalesReceivablesSetup."Posted Invoice Nos." = '' then begin
            SalesReceivablesSetup."Posted Invoice Nos." := DemoCodeTok;
            SalesReceivablesSetup."Invoice Nos." := DemoCodeTok;
            SalesReceivablesSetup.Modify(true);
        end;
    end;

    local procedure EnsureGLAccount(AccNo: Code[20]; AccName: Text[100]): Code[20]
    var
        GLAccount: Record "G/L Account";
    begin
        if GLAccount.Get(AccNo) then
            exit(AccNo);
        GLAccount.Init();
        GLAccount."No." := AccNo;
        GLAccount.Name := AccName;
        GLAccount."Account Type" := GLAccount."Account Type"::Posting;
        GLAccount."Direct Posting" := true;
        GLAccount.Insert(true);
        exit(AccNo);
    end;

    local procedure EnsureUnitOfMeasure(CodeValue: Code[10]; DescriptionValue: Text[50])
    var
        UnitOfMeasure: Record "Unit of Measure";
    begin
        if UnitOfMeasure.Get(CodeValue) then
            exit;
        UnitOfMeasure.Init();
        UnitOfMeasure.Code := CodeValue;
        UnitOfMeasure.Description := DescriptionValue;
        UnitOfMeasure.Insert(true);
    end;

    local procedure SeedLanguages(): Integer
    var
        Created: Integer;
    begin
        if EnsureLanguage('ENU', 'English (United States)') then
            Created += 1;
        if EnsureLanguage('DEU', 'German') then
            Created += 1;
        if EnsureLanguage('FRA', 'French') then
            Created += 1;
        if EnsureLanguage('UKR', 'Ukrainian') then
            Created += 1;
        exit(Created);
    end;

    local procedure EnsureLanguage(LangCode: Code[10]; LangName: Text[50]): Boolean
    var
        Language: Record Language;
    begin
        if Language.Get(LangCode) then
            exit(false);
        Language.Init();
        Language.Code := LangCode;
        Language.Name := LangName;
        Language.Insert(true);
        exit(true);
    end;

    local procedure SeedItems(): Integer
    var
        Created: Integer;
    begin
        if EnsureItem('CHEM-001', 'Sulfuric Acid 98%', true) then
            Created += 1;
        if EnsureItem('CHEM-002', 'Sodium Hydroxide Pellets', true) then
            Created += 1;
        if EnsureItem('CHEM-003', 'Acetone Technical Grade', true) then
            Created += 1;
        if EnsureItem('CHEM-004', 'Hydrochloric Acid 37%', true) then
            Created += 1;
        if EnsureItem('NONCHEM-001', 'Safety Goggles', false) then
            Created += 1;
        exit(Created);
    end;

    local procedure EnsureItem(ItemNo: Code[20]; DescriptionText: Text[100]; SDSRequired: Boolean): Boolean
    var
        Item: Record Item;
        DemoCodeTok: Code[20];
        IsNew: Boolean;
    begin
        DemoCodeTok := 'SDS-DEMO';
        IsNew := not Item.Get(ItemNo);
        if IsNew then begin
            Item.Init();
            Item."No." := ItemNo;
            Item.Description := DescriptionText;
            Item.Type := Item.Type::"Non-Inventory";
            Item."Base Unit of Measure" := 'PCS';
            Item."SDS Required" := SDSRequired;
            Item."Gen. Prod. Posting Group" := DemoCodeTok;
            Item."VAT Prod. Posting Group" := DemoCodeTok;
            Item."Inventory Posting Group" := DemoCodeTok;
            Item."Unit Price" := 100;
            Item.Insert(true);
            EnsureItemUnitOfMeasure(ItemNo, 'PCS');
        end else begin
            if Item."Gen. Prod. Posting Group" = '' then
                Item."Gen. Prod. Posting Group" := DemoCodeTok;
            if Item."VAT Prod. Posting Group" = '' then
                Item."VAT Prod. Posting Group" := DemoCodeTok;
            Item."SDS Required" := SDSRequired;
            Item.Modify(true);
            EnsureItemUnitOfMeasure(ItemNo, 'PCS');
        end;
        exit(IsNew);
    end;

    local procedure EnsureItemUnitOfMeasure(ItemNo: Code[20]; UOMCode: Code[10])
    var
        ItemUnitOfMeasure: Record "Item Unit of Measure";
    begin
        if ItemUnitOfMeasure.Get(ItemNo, UOMCode) then
            exit;
        ItemUnitOfMeasure.Init();
        ItemUnitOfMeasure."Item No." := ItemNo;
        ItemUnitOfMeasure.Code := UOMCode;
        ItemUnitOfMeasure."Qty. per Unit of Measure" := 1;
        ItemUnitOfMeasure.Insert(true);
    end;

    local procedure SeedCustomers(): Integer
    var
        Created: Integer;
    begin
        if EnsureCustomer('CUST-EN-OK', 'Acme Chemicals Ltd (EN)', 'ENU', 'acme-en@example.com', true) then
            Created += 1;
        if EnsureCustomer('CUST-DE-OK', 'Rhein Chemie GmbH (DE)', 'DEU', 'rhein-de@example.com', true) then
            Created += 1;
        if EnsureCustomer('CUST-FALLBACK', 'Kyiv Lab Supply (UKR Fallback)', 'UKR', 'kyiv-lab@example.com', true) then
            Created += 1;
        if EnsureCustomer('CUST-NO-EMAIL', 'No Email Industrial', 'ENU', '', true) then
            Created += 1;
        if EnsureCustomer('CUST-DISABLED', 'Opt-Out Chemicals', 'ENU', 'optout@example.com', false) then
            Created += 1;
        exit(Created);
    end;

    local procedure EnsureCustomer(CustNo: Code[20]; CustName: Text[100]; LangCode: Code[10]; EmailText: Text[80]; DeliveryEnabled: Boolean): Boolean
    var
        Customer: Record Customer;
        DemoCodeTok: Code[20];
        IsNew: Boolean;
    begin
        DemoCodeTok := 'SDS-DEMO';
        IsNew := not Customer.Get(CustNo);
        if IsNew then begin
            Customer.Init();
            Customer."No." := CustNo;
            Customer.Name := CustName;
            Customer."Language Code" := LangCode;
            Customer."E-Mail" := EmailText;
            Customer."SDS Delivery Enabled" := DeliveryEnabled;
            Customer."SDS Recipient Email" := EmailText;
            Customer."Customer Posting Group" := DemoCodeTok;
            Customer."Gen. Bus. Posting Group" := DemoCodeTok;
            Customer."VAT Bus. Posting Group" := DemoCodeTok;
            Customer.Insert(true);
        end else begin
            if Customer."Customer Posting Group" = '' then
                Customer."Customer Posting Group" := DemoCodeTok;
            if Customer."Gen. Bus. Posting Group" = '' then
                Customer."Gen. Bus. Posting Group" := DemoCodeTok;
            if Customer."VAT Bus. Posting Group" = '' then
                Customer."VAT Bus. Posting Group" := DemoCodeTok;
            Customer."SDS Delivery Enabled" := DeliveryEnabled;
            if (Customer."SDS Recipient Email" = '') and (EmailText <> '') then
                Customer."SDS Recipient Email" := EmailText;
            Customer.Modify(true);
        end;
        exit(IsNew);
    end;

    local procedure SeedSDSDocuments(): Integer
    var
        Created: Integer;
    begin
        if EnsureSDSDocument('CHEM-001', 'ENU', '1.0', Today() - 30, CalcDate('<+1Y>', Today()), true) then
            Created += 1;
        if EnsureSDSDocument('CHEM-001', 'DEU', '1.0', Today() - 30, CalcDate('<+1Y>', Today()), true) then
            Created += 1;
        if EnsureSDSDocument('CHEM-002', 'ENU', '1.0', Today() - 60, Today() + 10, true) then
            Created += 1;
        if EnsureSDSDocument('CHEM-003', 'ENU', '1.0', Today() - 5, CalcDate('<+1Y>', Today()), false) then
            Created += 1;
        if EnsureSDSDocument('CHEM-004', 'ENU', '1.0', Today() - 90, CalcDate('<+1Y>', Today()), true) then
            Created += 1;
        if EnsureSDSDocument('CHEM-004', 'ENU', '2.0', Today() - 1, CalcDate('<+1Y>', Today()), true) then
            Created += 1;
        exit(Created);
    end;

    local procedure EnsureSDSDocument(ItemNo: Code[20]; LangCode: Code[10]; VersionNo: Code[20]; RevDate: Date; ValidUntilDate: Date; ActivateDoc: Boolean): Boolean
    var
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        SDSDocument.SetRange("Item No.", ItemNo);
        SDSDocument.SetRange("Language Code", LangCode);
        SDSDocument.SetRange("Version No.", VersionNo);
        if not SDSDocument.IsEmpty() then
            exit(false);

        SDSDocument.Init();
        SDSDocument.Validate("Item No.", ItemNo);
        SDSDocument.Validate("Language Code", LangCode);
        SDSDocument.Validate("Version No.", VersionNo);
        SDSDocument.Validate("Revision Date", RevDate);
        SDSDocument.Validate("Valid Until", ValidUntilDate);
        SDSDocument.Insert(true);

        BuildMinimalPdf(ItemNo + '_' + LangCode, VersionNo, TempBlob);
        TempBlob.CreateInStream(InStr);
        SDSDocumentMgt.SaveFile(SDSDocument, ItemNo + '_' + LangCode + '_v' + VersionNo + '.pdf', InStr);

        if ActivateDoc then
            SDSDocumentMgt.Activate(SDSDocument);
        exit(true);
    end;

    local procedure SeedDraftInvoices(): Integer
    var
        Created: Integer;
    begin
        if EnsureDraftInvoice('SDS-DEMO-INV-1', 'CUST-EN-OK') then begin
            AddInvoiceLine('SDS-DEMO-INV-1', 10000, 'CHEM-001', 2);
            AddInvoiceLine('SDS-DEMO-INV-1', 20000, 'NONCHEM-001', 5);
            AddInvoiceLine('SDS-DEMO-INV-1', 30000, 'CHEM-001', 1);
            Created += 1;
        end;

        if EnsureDraftInvoice('SDS-DEMO-INV-2', 'CUST-DE-OK') then begin
            AddInvoiceLine('SDS-DEMO-INV-2', 10000, 'CHEM-001', 1);
            AddInvoiceLine('SDS-DEMO-INV-2', 20000, 'CHEM-003', 1);
            Created += 1;
        end;

        if EnsureDraftInvoice('SDS-DEMO-INV-3', 'CUST-NO-EMAIL') then begin
            AddInvoiceLine('SDS-DEMO-INV-3', 10000, 'CHEM-001', 1);
            Created += 1;
        end;

        if EnsureDraftInvoice('SDS-DEMO-INV-4', 'CUST-FALLBACK') then begin
            AddInvoiceLine('SDS-DEMO-INV-4', 10000, 'CHEM-004', 3);
            Created += 1;
        end;

        exit(Created);
    end;

    local procedure EnsureDraftInvoice(InvNo: Code[20]; CustNo: Code[20]): Boolean
    var
        SalesHeader: Record "Sales Header";
    begin
        if SalesHeader.Get(SalesHeader."Document Type"::Invoice, InvNo) then
            exit(false);
        SalesHeader.Init();
        SalesHeader."Document Type" := SalesHeader."Document Type"::Invoice;
        SalesHeader."No." := InvNo;
        SalesHeader.Insert(true);
        SalesHeader.Validate("Sell-to Customer No.", CustNo);
        SalesHeader.Validate("Posting Date", Today());
        SalesHeader.Validate("Document Date", Today());
        SalesHeader.Modify(true);
        exit(true);
    end;

    local procedure AddInvoiceLine(InvNo: Code[20]; LineNo: Integer; ItemNo: Code[20]; Qty: Decimal)
    var
        SalesLine: Record "Sales Line";
    begin
        if SalesLine.Get(SalesLine."Document Type"::Invoice, InvNo, LineNo) then
            exit;
        SalesLine.Init();
        SalesLine."Document Type" := SalesLine."Document Type"::Invoice;
        SalesLine."Document No." := InvNo;
        SalesLine."Line No." := LineNo;
        SalesLine.Type := SalesLine.Type::Item;
        SalesLine."No." := ItemNo;
        SalesLine.Validate("No.", ItemNo);
        SalesLine.Validate(Quantity, Qty);
        SalesLine.Insert(true);
    end;
}
