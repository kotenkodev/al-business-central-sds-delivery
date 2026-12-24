namespace MsdsDispatch.Test.Demo;

using Microsoft.Finance.GeneralLedger.Account;
using Microsoft.Finance.GeneralLedger.Setup;
using Microsoft.Finance.VAT.Setup;
using Microsoft.Foundation.Address;
using Microsoft.Foundation.NoSeries;
using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Inventory.Ledger;
using Microsoft.Inventory.Setup;
using Microsoft.Sales.Customer;
using Microsoft.Sales.Document;
using Microsoft.Sales.Posting;
using Microsoft.Sales.Receivables;
using Microsoft.Sales.Setup;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.Globalization;
using System.Utilities;

/// <summary>
/// Creates and removes the records of the demo scenarios. Every number starts with the demo prefix, so nothing else in the
/// company is changed.
/// </summary>
codeunit 50561 "MSDS Demo Data"
{
    var
        DemoCodeTok: Label 'MSDS-DEMO', Locked = true;
        DemoPrefixTok: Label 'MSDSDEMO-', Locked = true;
        PiecesUoMTok: Label 'PCS', Locked = true;
        EnglishTok: Label 'ENU', Locked = true;
        GermanTok: Label 'DEU', Locked = true;
        UkrainianTok: Label 'UKR', Locked = true;
        EnglishCountryTok: Label 'DEMO-EN', Locked = true;
        GermanCountryTok: Label 'DEMO-DE', Locked = true;
        UkrainianCountryTok: Label 'DEMO-UA', Locked = true;
        NoLanguageCountryTok: Label 'DEMO-NO', Locked = true;
        DownloadTitleLbl: Label 'Download Sample MSDS PDF', Comment = 'Dialog title when downloading the sample PDF';
        PdfFilterTok: Label 'PDF Files (*.pdf)|*.pdf', Locked = true;

    procedure EnsureBaseData()
    begin
        EnsureUnitOfMeasure(PiecesUoMTok, 'Pieces');
        EnsurePostingSetup();
        EnsureLanguage(EnglishTok, 'English (United States)');
        EnsureLanguage(GermanTok, 'German');
        EnsureLanguage(UkrainianTok, 'Ukrainian');
        SetCountry(EnglishCountryTok, 'MSDS Demo: English', EnglishTok);
        SetCountry(GermanCountryTok, 'MSDS Demo: German', GermanTok);
        SetCountry(UkrainianCountryTok, 'MSDS Demo: Ukrainian', UkrainianTok);
        SetCountry(NoLanguageCountryTok, 'MSDS Demo: no language', '');
    end;

    procedure English(): Code[10]
    begin
        exit(EnglishTok);
    end;

    procedure German(): Code[10]
    begin
        exit(GermanTok);
    end;

    procedure EnglishCountry(): Code[10]
    begin
        exit(EnglishCountryTok);
    end;

    procedure GermanCountry(): Code[10]
    begin
        exit(GermanCountryTok);
    end;

    procedure UkrainianCountry(): Code[10]
    begin
        exit(UkrainianCountryTok);
    end;

    procedure NoLanguageCountry(): Code[10]
    begin
        exit(NoLanguageCountryTok);
    end;

    procedure DemoNo(ScenarioCode: Code[10]; Suffix: Code[5]): Code[20]
    begin
        exit(CopyStr(DemoPrefixTok + ScenarioCode + '-' + Suffix, 1, 20));
    end;

    procedure DemoFilter(ScenarioCode: Code[10]): Text
    begin
        exit(DemoPrefixTok + ScenarioCode + '-*');
    end;

    procedure AllDemoFilter(): Text
    begin
        exit(DemoPrefixTok + '*');
    end;

    /// <summary>
    /// Deletes the SDS with their versions, the dispatches and unposted sales documents. Posted invoices cannot be deleted, so items and
    /// customers stay when they have ledger entries.
    /// </summary>
    procedure DeleteTransactions(NoFilter: Text)
    var
        SalesHeader: Record "Sales Header";
        MSDSDispatch: Record "MSDS Dispatch";
        SDS: Record "MSDS SDS";
        SDSVersion: Record "MSDS SDS Version";
        SDSFilter: Text;
    begin
        SalesHeader.SetFilter("No.", NoFilter);
        SalesHeader.DeleteAll(true);

        MSDSDispatch.SetFilter("Customer No.", NoFilter);
        MSDSDispatch.DeleteAll(true);

        SDSFilter := GetSDSFilter(NoFilter);
        SDSVersion.SetFilter("SDS No.", SDSFilter);
        SDSVersion.ModifyAll(Status, SDSVersion.Status::Draft);
        SDSVersion.DeleteAll(true);
        SDS.SetFilter("No.", SDSFilter);
        SDS.DeleteAll(true);
    end;

    /// <summary>
    /// Returns the filter for the SDS of the demo data. An SDS that the tester creates from a demo item gets a number like
    /// SDS-0001, so it is found by its items. An SDS that also covers another item is not demo data.
    /// </summary>
    procedure GetSDSFilter(NoFilter: Text) SDSFilter: Text
    var
        ItemSDS: Record "MSDS Item SDS";
        OtherItemSDS: Record "MSDS Item SDS";
    begin
        SDSFilter := NoFilter;
        ItemSDS.SetFilter("Item No.", NoFilter);
        ItemSDS.SetFilter("SDS No.", '<>' + AllDemoFilter());
        OtherItemSDS.SetFilter("Item No.", '<>' + AllDemoFilter());
        if ItemSDS.FindSet() then
            repeat
                OtherItemSDS.SetRange("SDS No.", ItemSDS."SDS No.");
                if OtherItemSDS.IsEmpty() then
                    SDSFilter += '|' + ItemSDS."SDS No.";
            until ItemSDS.Next() = 0;
    end;

    procedure DeleteItemsAndCustomers(NoFilter: Text)
    var
        CustLedgerEntry: Record "Cust. Ledger Entry";
        Customer: Record Customer;
        Item: Record Item;
        ItemLedgerEntry: Record "Item Ledger Entry";
    begin
        Item.SetFilter("No.", NoFilter);
        if Item.FindSet(true) then
            repeat
                ItemLedgerEntry.SetRange("Item No.", Item."No.");
                if ItemLedgerEntry.IsEmpty() then
                    Item.Delete(true);
            until Item.Next() = 0;

        Customer.SetFilter("No.", NoFilter);
        if Customer.FindSet(true) then
            repeat
                CustLedgerEntry.SetRange("Customer No.", Customer."No.");
                if CustLedgerEntry.IsEmpty() then
                    Customer.Delete(true);
            until Customer.Next() = 0;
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
        DownloadFromStream(InStr, DownloadTitleLbl, '', PdfFilterTok, FileName);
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
            'BT /F1 14 Tf 72 720 Td (MSDS Demo: ' + SanitizePdfText(Title) + ' v' + SanitizePdfText(VersionNo) + ') Tj ET' + LF +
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
        GLAccNo: Code[20];
    begin
        GLAccNo := EnsureGLAccount('99100', 'MSDS Demo Revenue/AR');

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
            GenBusPostingGroup.Description := 'MSDS Demo Gen. Bus.';
            GenBusPostingGroup.Insert(true);
        end;

        if not GenProdPostingGroup.Get(DemoCodeTok) then begin
            GenProdPostingGroup.Init();
            GenProdPostingGroup.Code := DemoCodeTok;
            GenProdPostingGroup.Description := 'MSDS Demo Gen. Prod.';
            GenProdPostingGroup.Insert(true);
        end;

        if not GeneralPostingSetup.Get(DemoCodeTok, DemoCodeTok) then begin
            GeneralPostingSetup.Init();
            GeneralPostingSetup."Gen. Bus. Posting Group" := DemoCodeTok;
            GeneralPostingSetup."Gen. Prod. Posting Group" := DemoCodeTok;
            GeneralPostingSetup.Insert(true);
        end;
        SetIfBlank(GeneralPostingSetup."Sales Account", GLAccNo);
        SetIfBlank(GeneralPostingSetup."Sales Credit Memo Account", GLAccNo);
        SetIfBlank(GeneralPostingSetup."Sales Line Disc. Account", GLAccNo);
        SetIfBlank(GeneralPostingSetup."Sales Inv. Disc. Account", GLAccNo);
        SetIfBlank(GeneralPostingSetup."COGS Account", GLAccNo);
        SetIfBlank(GeneralPostingSetup."Inventory Adjmt. Account", GLAccNo);
        GeneralPostingSetup.Modify(true);

        if not CustPostingGroup.Get(DemoCodeTok) then begin
            CustPostingGroup.Init();
            CustPostingGroup.Code := DemoCodeTok;
            CustPostingGroup.Description := 'MSDS Demo Customer Posting';
            CustPostingGroup.Insert(true);
        end;
        SetIfBlank(CustPostingGroup."Receivables Account", GLAccNo);
        SetIfBlank(CustPostingGroup."Invoice Rounding Account", GLAccNo);
        CustPostingGroup.Modify(true);

        if not InvPostingGroup.Get(DemoCodeTok) then begin
            InvPostingGroup.Init();
            InvPostingGroup.Code := DemoCodeTok;
            InvPostingGroup.Description := 'MSDS Demo Inventory';
            InvPostingGroup.Insert(true);
        end;

        if not VATBusPostingGroup.Get(DemoCodeTok) then begin
            VATBusPostingGroup.Init();
            VATBusPostingGroup.Code := DemoCodeTok;
            VATBusPostingGroup.Description := 'MSDS Demo VAT Bus.';
            VATBusPostingGroup.Insert(true);
        end;

        if not VATProdPostingGroup.Get(DemoCodeTok) then begin
            VATProdPostingGroup.Init();
            VATProdPostingGroup.Code := DemoCodeTok;
            VATProdPostingGroup.Description := 'MSDS Demo VAT Prod.';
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
        SetIfBlank(VATPostingSetup."Sales VAT Account", GLAccNo);
        SetIfBlank(VATPostingSetup."Purchase VAT Account", GLAccNo);
        VATPostingSetup.Modify(true);

        if not NoSeries.Get(DemoCodeTok) then begin
            NoSeries.Init();
            NoSeries.Code := DemoCodeTok;
            NoSeries.Description := 'MSDS Demo Posted Invoices';
            NoSeries."Default Nos." := true;
            NoSeries."Manual Nos." := true;
            NoSeries.Insert(true);

            NoSeriesLine.Init();
            NoSeriesLine."Series Code" := DemoCodeTok;
            NoSeriesLine."Line No." := 10000;
            NoSeriesLine."Starting No." := 'MSDS-PINV-0001';
            NoSeriesLine."Ending No." := 'MSDS-PINV-9999';
            NoSeriesLine.Insert(true);
        end;

        if not SalesReceivablesSetup.Get() then begin
            SalesReceivablesSetup.Init();
            SalesReceivablesSetup.Insert(true);
        end;
        if SalesReceivablesSetup."Posted Invoice Nos." = '' then
            SalesReceivablesSetup."Posted Invoice Nos." := DemoCodeTok;
        if SalesReceivablesSetup."Invoice Nos." = '' then
            SalesReceivablesSetup."Invoice Nos." := DemoCodeTok;
        if SalesReceivablesSetup."Posted Shipment Nos." = '' then
            SalesReceivablesSetup."Posted Shipment Nos." := DemoCodeTok;
        if SalesReceivablesSetup."Order Nos." = '' then
            SalesReceivablesSetup."Order Nos." := DemoCodeTok;
        SalesReceivablesSetup.Modify(true);
    end;

    local procedure SetIfBlank(var AccountNo: Code[20]; NewAccountNo: Code[20])
    begin
        if AccountNo = '' then
            AccountNo := NewAccountNo;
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

    local procedure SetCountry(CountryCode: Code[10]; CountryName: Text[50]; LangCode: Code[10])
    var
        CountryRegion: Record "Country/Region";
    begin
        if not CountryRegion.Get(CountryCode) then begin
            CountryRegion.Init();
            CountryRegion.Code := CountryCode;
            CountryRegion.Name := CountryName;
            CountryRegion.Insert(true);
        end;
        CountryRegion."MSDS Language Code" := LangCode;
        CountryRegion.Modify(true);
    end;

    local procedure EnsureLanguage(LangCode: Code[10]; LangName: Text[50])
    var
        Language: Record Language;
    begin
        if Language.Get(LangCode) then
            exit;
        Language.Init();
        Language.Code := LangCode;
        Language.Name := LangName;
        Language.Insert(true);
    end;

    procedure SetItem(ItemNo: Code[20]; DescriptionText: Text[100]; MSDSRequired: Boolean)
    var
        Item: Record Item;
    begin
        if not Item.Get(ItemNo) then begin
            Item.Init();
            Item."No." := ItemNo;
            Item.Insert(true);
            EnsureItemUnitOfMeasure(ItemNo, PiecesUoMTok);
        end;
        Item.Description := DescriptionText;
        Item.Type := Item.Type::"Non-Inventory";
        Item."Base Unit of Measure" := PiecesUoMTok;
        Item."Sales Unit of Measure" := PiecesUoMTok;
        Item."Gen. Prod. Posting Group" := DemoCodeTok;
        Item."VAT Prod. Posting Group" := DemoCodeTok;
        Item."Unit Price" := 100;
        Item."MSDS Required" := MSDSRequired;
        Item.Modify(true);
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

    procedure SetCustomer(CustNo: Code[20]; CustName: Text[100]; CountryCode: Code[10]; EmailText: Text[80]; DispatchEnabled: Boolean)
    var
        Customer: Record Customer;
    begin
        if not Customer.Get(CustNo) then begin
            Customer.Init();
            Customer."No." := CustNo;
            Customer.Insert(true);
        end;
        Customer.Name := CustName;
        Customer."Country/Region Code" := CountryCode;
        Customer."E-Mail" := EmailText;
        Customer."MSDS Dispatch Enabled" := DispatchEnabled;
        Customer."Customer Posting Group" := DemoCodeTok;
        Customer."Gen. Bus. Posting Group" := DemoCodeTok;
        Customer."VAT Bus. Posting Group" := DemoCodeTok;
        Customer.Modify(true);
    end;

    procedure CreateSDS(SDSNo: Code[20]; NameText: Text[100])
    var
        SDS: Record "MSDS SDS";
    begin
        if SDS.Get(SDSNo) then
            exit;
        SDS."No." := SDSNo;
        SDS.Name := NameText;
        SDS.Insert(true);
    end;

    procedure LinkItem(ItemNo: Code[20]; SDSNo: Code[20])
    var
        ItemSDS: Record "MSDS Item SDS";
    begin
        if ItemSDS.Get(ItemNo, SDSNo) then
            exit;
        ItemSDS."Item No." := ItemNo;
        ItemSDS."SDS No." := SDSNo;
        ItemSDS.Insert(true);
    end;

    procedure CreateDraftDocument(SDSNo: Code[20]; LangCode: Code[10]; VersionNo: Code[20]; RevisionDate: Date; WithFile: Boolean; var SDSVersion: Record "MSDS SDS Version")
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        Clear(SDSVersion);
        SDSVersion.Validate("SDS No.", SDSNo);
        SDSVersion.Validate("Language Code", LangCode);
        SDSVersion.Validate("Version No.", VersionNo);
        SDSVersion.Validate("Revision Date", RevisionDate);
        SDSVersion.Validate("Valid Until", CalcDate('<+1Y>', Today()));
        SDSVersion.Insert(true);
        if not WithFile then
            exit;

        BuildMinimalPdf(SDSNo + '_' + LangCode, VersionNo, TempBlob);
        TempBlob.CreateInStream(InStr);
        MSDSDocumentMgt.SaveFile(SDSVersion, SDSNo + '_' + LangCode + '_v' + VersionNo + '.pdf', InStr);
    end;

    procedure CreateActiveDocument(SDSNo: Code[20]; LangCode: Code[10]; VersionNo: Code[20]; RevisionDate: Date; var SDSVersion: Record "MSDS SDS Version")
    var
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        CreateDraftDocument(SDSNo, LangCode, VersionNo, RevisionDate, true, SDSVersion);
        MSDSDocumentMgt.Activate(SDSVersion);

        // Invoices posted in an earlier run of the scenario would start an update that the scenario does not expect.
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersion."Entry No.");
        MSDSDispatch.DeleteAll(true);
    end;

    procedure CreateSalesDocument(DocumentType: Enum "Sales Document Type"; DocNo: Code[20]; CustNo: Code[20]; var SalesHeader: Record "Sales Header")
    begin
        Clear(SalesHeader);
        SalesHeader.SetHideValidationDialog(true);
        SalesHeader."Document Type" := DocumentType;
        SalesHeader."No." := DocNo;
        SalesHeader.Insert(true);
        SalesHeader.Validate("Sell-to Customer No.", CustNo);
        SalesHeader.Validate("Posting Date", Today());
        SalesHeader.Validate("Document Date", Today());
        SalesHeader."External Document No." := DocNo;
        SalesHeader.Modify(true);
    end;

    procedure AddSalesLine(SalesHeader: Record "Sales Header"; ItemNo: Code[20]; Qty: Decimal; QtyToInvoice: Decimal)
    var
        SalesLine: Record "Sales Line";
        LineNo: Integer;
    begin
        SalesLine.SetRange("Document Type", SalesHeader."Document Type");
        SalesLine.SetRange("Document No.", SalesHeader."No.");
        SalesLine.SetLoadFields("Line No.");
        if SalesLine.FindLast() then
            LineNo := SalesLine."Line No.";

        Clear(SalesLine);
        SalesLine."Document Type" := SalesHeader."Document Type";
        SalesLine."Document No." := SalesHeader."No.";
        SalesLine."Line No." := LineNo + 10000;
        SalesLine.Validate(Type, SalesLine.Type::Item);
        SalesLine.Validate("No.", ItemNo);
        SalesLine.Validate(Quantity, Qty);
        if SalesHeader."Document Type" = SalesHeader."Document Type"::Order then begin
            SalesLine.Validate("Qty. to Ship", QtyToInvoice);
            SalesLine.Validate("Qty. to Invoice", QtyToInvoice);
        end;
        SalesLine.Insert(true);
    end;

    procedure PostSalesDocument(var SalesHeader: Record "Sales Header")
    begin
        SalesHeader.Ship := true;
        SalesHeader.Invoice := true;
        Codeunit.Run(Codeunit::"Sales-Post", SalesHeader);
    end;
}
