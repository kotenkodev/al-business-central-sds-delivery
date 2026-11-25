codeunit 50561 "SDS Demo Data"
{
    Access = Public;

    var
        DemoSeededMsg: Label 'Demo data seeded: %1 languages, %2 items, %3 customers, %4 draft invoices.', Comment = '%1=Languages, %2=Items, %3=Customers, %4=Invoices';
        DemoClearedMsg: Label 'Demo data cleared.';

    procedure SeedAll(): Text
    var
        LangCount: Integer;
        ItemCount: Integer;
        CustCount: Integer;
        InvCount: Integer;
    begin
        EnsureUnitOfMeasure('PCS', 'Pieces');
        LangCount := SeedLanguages();
        ItemCount := SeedItems();
        CustCount := SeedCustomers();
        InvCount := SeedDraftInvoices();
        exit(StrSubstNo(DemoSeededMsg, LangCount, ItemCount, CustCount, InvCount));
    end;

    procedure ClearDemoData(): Text
    var
        SalesHeader: Record "Sales Header";
        Item: Record Item;
        Customer: Record Customer;
    begin
        SalesHeader.SetRange("Document Type", SalesHeader."Document Type"::Invoice);
        SalesHeader.SetFilter("No.", 'SDS-DEMO-*');
        SalesHeader.DeleteAll(true);

        Item.SetFilter("No.", 'CHEM-*|NONCHEM-*');
        Item.DeleteAll(true);

        Customer.SetFilter("No.", 'CUST-*');
        Customer.DeleteAll(true);

        exit(DemoClearedMsg);
    end;

    procedure DownloadSamplePdf(Title: Text; VersionNo: Code[20])
    var
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        FileName: Text;
    begin
        BuildMinimalPdf(Title, VersionNo, TempBlob);
        TempBlob.CreateInStream(InStr);
        FileName := Title + '_' + VersionNo + '.pdf';
        DownloadFromStream(InStr, 'Download Sample SDS PDF', '', 'PDF Files (*.pdf)|*.pdf', FileName);
    end;

    procedure BuildMinimalPdf(Title: Text; VersionNo: Code[20]; var TempBlob: Codeunit "Temp Blob")
    var
        OutStr: OutStream;
        PdfText: Text;
        LF: Char;
    begin
        // Minimal valid single-page PDF 1.4 payload for testing uploads and email attachments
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
        // Standard chemical item (for Active multi-language SDS)
        if EnsureItem('CHEM-001', 'Sulfuric Acid 98%') then
            Created += 1;
        // Chemical item for Expiring Soon / Expired edge cases
        if EnsureItem('CHEM-002', 'Sodium Hydroxide Pellets') then
            Created += 1;
        // Chemical item with no Active SDS (Draft-only / Missing edge case)
        if EnsureItem('CHEM-003', 'Acetone Technical Grade') then
            Created += 1;
        // Chemical item for Superseded -> New Version Update edge case
        if EnsureItem('CHEM-004', 'Hydrochloric Acid 37%') then
            Created += 1;
        // Non-chemical item for mixed-invoice and non-SDS filtering edge cases
        if EnsureItem('NONCHEM-001', 'Safety Goggles') then
            Created += 1;
        exit(Created);
    end;

    local procedure EnsureItem(ItemNo: Code[20]; DescriptionText: Text[100]): Boolean
    var
        Item: Record Item;
    begin
        if Item.Get(ItemNo) then
            exit(false);
        Item.Init();
        Item."No." := ItemNo;
        Item.Description := DescriptionText;
        Item.Type := Item.Type::Inventory;
        Item."Base Unit of Measure" := 'PCS';
        Item.Insert(true);
        exit(true);
    end;

    local procedure SeedCustomers(): Integer
    var
        Created: Integer;
    begin
        if EnsureCustomer('CUST-EN-OK', 'Acme Chemicals Ltd (EN)', 'ENU', 'acme-en@example.com') then
            Created += 1;
        if EnsureCustomer('CUST-DE-OK', 'Rhein Chemie GmbH (DE)', 'DEU', 'rhein-de@example.com') then
            Created += 1;
        // Language with no dedicated SDS to test Default Language fallback
        if EnsureCustomer('CUST-FALLBACK', 'Kyiv Lab Supply (UKR Fallback)', 'UKR', 'kyiv-lab@example.com') then
            Created += 1;
        // Blank email to test Failed delivery handling
        if EnsureCustomer('CUST-NO-EMAIL', 'No Email Industrial', 'ENU', '') then
            Created += 1;
        // Customer intended for SDS Delivery Enabled = false
        if EnsureCustomer('CUST-DISABLED', 'Opt-Out Chemicals', 'ENU', 'optout@example.com') then
            Created += 1;
        exit(Created);
    end;

    local procedure EnsureCustomer(CustNo: Code[20]; CustName: Text[100]; LangCode: Code[10]; EmailText: Text[80]): Boolean
    var
        Customer: Record Customer;
    begin
        if Customer.Get(CustNo) then
            exit(false);
        Customer.Init();
        Customer."No." := CustNo;
        Customer.Name := CustName;
        Customer."Language Code" := LangCode;
        Customer."E-Mail" := EmailText;
        Customer.Insert(true);
        exit(true);
    end;

    local procedure SeedDraftInvoices(): Integer
    var
        Created: Integer;
    begin
        // Mixed chemical + non-chemical + duplicate chemical item to test deduplication
        if EnsureDraftInvoice('SDS-DEMO-INV-1', 'CUST-EN-OK') then begin
            AddInvoiceLine('SDS-DEMO-INV-1', 10000, 'CHEM-001', 2);
            AddInvoiceLine('SDS-DEMO-INV-1', 20000, 'NONCHEM-001', 5);
            AddInvoiceLine('SDS-DEMO-INV-1', 30000, 'CHEM-001', 1);
            Created += 1;
        end;

        // German customer with chemical missing SDS (CHEM-003) + valid chemical (CHEM-001)
        if EnsureDraftInvoice('SDS-DEMO-INV-2', 'CUST-DE-OK') then begin
            AddInvoiceLine('SDS-DEMO-INV-2', 10000, 'CHEM-001', 1);
            AddInvoiceLine('SDS-DEMO-INV-2', 20000, 'CHEM-003', 1);
            Created += 1;
        end;

        // Customer with missing email
        if EnsureDraftInvoice('SDS-DEMO-INV-3', 'CUST-NO-EMAIL') then begin
            AddInvoiceLine('SDS-DEMO-INV-3', 10000, 'CHEM-001', 1);
            Created += 1;
        end;

        // Fallback language customer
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
        SalesHeader."Sell-to Customer No." := CustNo;
        SalesHeader."Bill-to Customer No." := CustNo;
        SalesHeader."Posting Date" := Today();
        SalesHeader."Document Date" := Today();
        SalesHeader.Insert(true);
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
        SalesLine.Quantity := Qty;
        SalesLine.Insert(true);
    end;
}
