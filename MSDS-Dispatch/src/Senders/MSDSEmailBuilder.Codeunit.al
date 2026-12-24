namespace MsdsDispatch.Senders;

using Microsoft.Foundation.Company;
using Microsoft.Inventory.Item;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.Globalization;

/// <summary>
/// Builds the subject, body and attachment names of an MSDS email in the language of the dispatch.
/// </summary>
codeunit 50516 "MSDS Email Builder"
{
    var
        DeliveryOrderSubjectLbl: Label 'Safety Data Sheets for order %1', Comment = '%1 = Sales order no.';
        DeliveryInvoiceSubjectLbl: Label 'Safety Data Sheets for invoice %1', Comment = '%1 = Posted sales invoice no.';
        DeliverySubjectLbl: Label 'Safety Data Sheets', Comment = 'Email subject of a delivery dispatch without an order or invoice no.';
        UpdateSubjectLbl: Label 'Updated Safety Data Sheet: %1 %2', Comment = '%1 = Item no., or SDS no. when the update is for several items, %2 = Item description or SDS name';
        GreetingLbl: Label 'Hello,', Comment = 'First line of the MSDS email.';
        DeliveryIntroLbl: Label 'Please find attached the Safety Data Sheets for the products delivered to you.', Comment = 'Email text of a delivery dispatch.';
        ManualIntroLbl: Label 'Please find attached the Safety Data Sheets for our products.', Comment = 'Email text of a dispatch that a user sends by hand: the customer may not have bought the products.';
        UpdateIntroLbl: Label 'A new version of the Safety Data Sheet is available for the products listed below, which you received from us in the last 12 months. Please find it attached.', Comment = 'Email text of an update dispatch.';
        UpdateReasonLbl: Label 'Under REACH Article 31(9), suppliers must provide the updated Safety Data Sheet to everyone they supplied the product to within the preceding 12 months.', Comment = 'Email text that explains why an update is sent.';
        ReplacesVersionLbl: Label 'Version %1 replaces version %2.', Comment = '%1 = New MSDS version no., %2 = Replaced MSDS version no.';
        OrderNoLbl: Label 'Order No.', Comment = 'Label in front of the sales order no. in the email.';
        ExternalDocumentNoLbl: Label 'Your Reference', Comment = 'Label in front of the order reference given by the customer in the email.';
        InvoiceNoLbl: Label 'Invoice No.', Comment = 'Label in front of the posted sales invoice no. in the email.';
        ItemNoColumnLbl: Label 'Item No.', Comment = 'Column header in the email table.';
        DescriptionColumnLbl: Label 'Description', Comment = 'Column header in the email table.';
        SDSNoColumnLbl: Label 'SDS No.', Comment = 'Column header in the email table. The name of the attached file starts with this number.';
        VersionColumnLbl: Label 'Version', Comment = 'Column header in the email table.';
        RevisionDateColumnLbl: Label 'Revision Date', Comment = 'Column header in the email table.';
        ClosingLbl: Label 'Best regards,', Comment = 'Closing line of the MSDS email, followed by the company name.';
        DateFormatTok: Label '<Year4>-<Month,2>-<Day,2>', Locked = true;
        AttachmentNameTok: Label '%1_%2_%3.pdf', Locked = true;
        FileNameInvalidCharsTok: Label '\/:*?"<>| ', Locked = true;
        FileNameReplacementCharsTok: Label '----------', Locked = true;

    /// <summary>
    /// Fills the subject and the HTML body of the dispatch, in the language of the dispatch.
    /// </summary>
    procedure Build(Dispatch: Record "MSDS Dispatch"; var Subject: Text; var Body: Text)
    var
        Language: Codeunit Language;
        OriginalLanguageId: Integer;
    begin
        OriginalLanguageId := GlobalLanguage();
        GlobalLanguage(Language.GetLanguageIdOrDefault(Dispatch."Language Code"));
        Subject := BuildSubject(Dispatch);
        Body := BuildBody(Dispatch);
        GlobalLanguage(OriginalLanguageId);
    end;

    /// <summary>
    /// Returns the name of the attached file: SDS no., language and version, without characters that a file name cannot hold.
    /// </summary>
    procedure GetAttachmentName(DispatchLine: Record "MSDS Dispatch Line"; LanguageCode: Code[10]): Text
    begin
        exit(StrSubstNo(AttachmentNameTok, ToFileNamePart(DispatchLine."SDS No."), ToFileNamePart(LanguageCode), ToFileNamePart(DispatchLine."Version No.")));
    end;

    local procedure BuildSubject(Dispatch: Record "MSDS Dispatch"): Text
    var
        DispatchLine: Record "MSDS Dispatch Line";
    begin
        if Dispatch.Reason = Dispatch.Reason::Update then begin
            FindFirstLine(Dispatch, DispatchLine);
            if DispatchLine.Count() > 1 then
                exit(StrSubstNo(UpdateSubjectLbl, DispatchLine."SDS No.", GetSDSName(DispatchLine."SDS No.")));
            exit(StrSubstNo(UpdateSubjectLbl, DispatchLine."Item No.", GetItemDescription(DispatchLine."Item No.", Dispatch."Language Code")));
        end;
        if Dispatch."Order No." <> '' then
            exit(StrSubstNo(DeliveryOrderSubjectLbl, Dispatch."Order No."));
        if Dispatch."Sales Invoice No." <> '' then
            exit(StrSubstNo(DeliveryInvoiceSubjectLbl, Dispatch."Sales Invoice No."));
        exit(DeliverySubjectLbl);
    end;

    local procedure BuildBody(Dispatch: Record "MSDS Dispatch"): Text
    var
        Body: TextBuilder;
    begin
        Body.Append(Paragraph(GreetingLbl));
        if Dispatch.Reason = Dispatch.Reason::Update then
            AppendUpdateText(Dispatch, Body)
        else
            AppendDeliveryText(Dispatch, Body);
        AppendLineTable(Dispatch, Body);
        Body.Append('<p>' + HtmlEncode(ClosingLbl) + '<br/>' + HtmlEncode(GetCompanyName()) + '</p>');
        exit(Body.ToText());
    end;

    local procedure AppendDeliveryText(Dispatch: Record "MSDS Dispatch"; var Body: TextBuilder)
    var
        References: Text;
    begin
        if Dispatch.Reason = Dispatch.Reason::Manual then
            Body.Append(Paragraph(ManualIntroLbl))
        else
            Body.Append(Paragraph(DeliveryIntroLbl));
        AppendReference(References, OrderNoLbl, Dispatch."Order No.");
        AppendReference(References, ExternalDocumentNoLbl, Dispatch."External Document No.");
        AppendReference(References, InvoiceNoLbl, Dispatch."Sales Invoice No.");
        if References <> '' then
            Body.Append('<p>' + References + '</p>');
    end;

    local procedure AppendUpdateText(Dispatch: Record "MSDS Dispatch"; var Body: TextBuilder)
    var
        DispatchLine: Record "MSDS Dispatch Line";
    begin
        Body.Append(Paragraph(UpdateIntroLbl));
        FindFirstLine(Dispatch, DispatchLine);
        if DispatchLine."Replaced Version No." <> '' then
            Body.Append(Paragraph(StrSubstNo(ReplacesVersionLbl, DispatchLine."Version No.", DispatchLine."Replaced Version No.")));
        Body.Append(Paragraph(UpdateReasonLbl));
    end;

    local procedure AppendLineTable(Dispatch: Record "MSDS Dispatch"; var Body: TextBuilder)
    var
        DispatchLine: Record "MSDS Dispatch Line";
        Descriptions: Dictionary of [Code[20], Text];
        SDSNames: Dictionary of [Code[20], Text];
        RevisionDates: Dictionary of [Integer, Date];
    begin
        DispatchLine.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        DispatchLine.SetRange("Line Status", DispatchLine."Line Status"::Ready);
        DispatchLine.SetLoadFields("Item No.", "SDS No.", "Version No.", "SDS Version Entry No.");
        if not DispatchLine.FindSet() then
            exit;
        ReadLineTexts(DispatchLine, Dispatch."Language Code", Descriptions, SDSNames, RevisionDates);

        Body.Append('<table border="1" cellpadding="4" style="border-collapse:collapse"><tr>');
        Body.Append(HeaderCell(ItemNoColumnLbl) + HeaderCell(DescriptionColumnLbl) + HeaderCell(SDSNoColumnLbl) + HeaderCell(VersionColumnLbl) + HeaderCell(RevisionDateColumnLbl));
        Body.Append('</tr>');
        DispatchLine.FindSet();
        repeat
            Body.Append('<tr>');
            Body.Append(Cell(DispatchLine."Item No."));
            if DispatchLine."Item No." = '' then
                Body.Append(Cell(GetText(SDSNames, DispatchLine."SDS No.")))
            else
                Body.Append(Cell(GetText(Descriptions, DispatchLine."Item No.")));
            Body.Append(Cell(DispatchLine."SDS No."));
            Body.Append(Cell(DispatchLine."Version No."));
            if RevisionDates.ContainsKey(DispatchLine."SDS Version Entry No.") then
                Body.Append(Cell(FormatDate(RevisionDates.Get(DispatchLine."SDS Version Entry No."))))
            else
                Body.Append(Cell(''));
            Body.Append('</tr>');
        until DispatchLine.Next() = 0;
        Body.Append('</table>');
    end;

    // Reads the data of all lines with one statement for each table: an invoice can have many lines.
    local procedure ReadLineTexts(var DispatchLine: Record "MSDS Dispatch Line"; LanguageCode: Code[10]; Descriptions: Dictionary of [Code[20], Text]; SDSNames: Dictionary of [Code[20], Text]; RevisionDates: Dictionary of [Integer, Date])
    var
        Item: Record Item;
        ItemTranslation: Record "Item Translation";
        SDS: Record "MSDS SDS";
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        ItemNos: List of [Code[20]];
        SDSNos: List of [Code[20]];
        SDSNosWithoutItem: List of [Code[20]];
    begin
        repeat
            if not SDSNos.Contains(DispatchLine."SDS No.") then
                SDSNos.Add(DispatchLine."SDS No.");
            if DispatchLine."Item No." = '' then
                SDSNosWithoutItem.Add(DispatchLine."SDS No.")
            else
                if not ItemNos.Contains(DispatchLine."Item No.") then
                    ItemNos.Add(DispatchLine."Item No.");
        until DispatchLine.Next() = 0;

        SDSVersion.SetLoadFields("Revision Date");
        SDSVersion.SetFilter("SDS No.", MSDSDocumentMgt.BuildFilter(SDSNos));
        SDSVersion.SetRange("Language Code", LanguageCode);
        if SDSVersion.FindSet() then
            repeat
                RevisionDates.Add(SDSVersion."Entry No.", SDSVersion."Revision Date");
            until SDSVersion.Next() = 0;

        if ItemNos.Count() > 0 then begin
            Item.SetLoadFields(Description);
            Item.SetFilter("No.", MSDSDocumentMgt.BuildFilter(ItemNos));
            if Item.FindSet() then
                repeat
                    Descriptions.Set(Item."No.", Item.Description);
                until Item.Next() = 0;

            ItemTranslation.SetLoadFields(Description);
            ItemTranslation.SetFilter("Item No.", MSDSDocumentMgt.BuildFilter(ItemNos));
            ItemTranslation.SetRange("Variant Code", '');
            ItemTranslation.SetRange("Language Code", LanguageCode);
            ItemTranslation.SetFilter(Description, '<>%1', '');
            if ItemTranslation.FindSet() then
                repeat
                    Descriptions.Set(ItemTranslation."Item No.", ItemTranslation.Description);
                until ItemTranslation.Next() = 0;
        end;

        if SDSNosWithoutItem.Count() > 0 then begin
            SDS.SetLoadFields(Name);
            SDS.SetFilter("No.", MSDSDocumentMgt.BuildFilter(SDSNosWithoutItem));
            if SDS.FindSet() then
                repeat
                    SDSNames.Add(SDS."No.", SDS.Name);
                until SDS.Next() = 0;
        end;
    end;

    local procedure GetText(Texts: Dictionary of [Code[20], Text]; No: Code[20]) Value: Text
    begin
        if Texts.Get(No, Value) then;
    end;

    local procedure FindFirstLine(Dispatch: Record "MSDS Dispatch"; var DispatchLine: Record "MSDS Dispatch Line")
    begin
        DispatchLine.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        if not DispatchLine.FindFirst() then
            Clear(DispatchLine);
    end;

    // The description in the language of the dispatch, from the item translations, else the item card.
    local procedure GetItemDescription(ItemNo: Code[20]; LanguageCode: Code[10]): Text
    var
        Item: Record Item;
        ItemTranslation: Record "Item Translation";
    begin
        ItemTranslation.SetLoadFields(Description);
        if ItemTranslation.Get(ItemNo, '', LanguageCode) then
            if ItemTranslation.Description <> '' then
                exit(ItemTranslation.Description);
        Item.SetLoadFields(Description);
        if Item.Get(ItemNo) then
            exit(Item.Description);
    end;

    local procedure GetSDSName(SDSNo: Code[20]): Text
    var
        SDS: Record "MSDS SDS";
    begin
        SDS.SetLoadFields(Name);
        if SDS.Get(SDSNo) then
            exit(SDS.Name);
    end;

    local procedure GetCompanyName(): Text
    var
        CompanyInformation: Record "Company Information";
    begin
        CompanyInformation.SetLoadFields(Name);
        if CompanyInformation.Get() then
            if CompanyInformation.Name <> '' then
                exit(CompanyInformation.Name);
        exit(CompanyName());
    end;

    local procedure AppendReference(var References: Text; Caption: Text; Value: Text)
    begin
        if Value = '' then
            exit;
        if References <> '' then
            References += '<br/>';
        References += HtmlEncode(Caption) + ': <b>' + HtmlEncode(Value) + '</b>';
    end;

    // A date written the same way in every language: the email goes to other countries.
    local procedure FormatDate(Value: Date): Text
    begin
        if Value = 0D then
            exit('');
        exit(Format(Value, 0, DateFormatTok));
    end;

    local procedure Paragraph(Value: Text): Text
    begin
        exit('<p>' + HtmlEncode(Value) + '</p>');
    end;

    local procedure HeaderCell(Value: Text): Text
    begin
        exit('<th align="left">' + HtmlEncode(Value) + '</th>');
    end;

    local procedure Cell(Value: Text): Text
    begin
        exit('<td>' + HtmlEncode(Value) + '</td>');
    end;

    local procedure HtmlEncode(Value: Text): Text
    begin
        exit(Value.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;').Replace('''', '&#39;'));
    end;

    local procedure ToFileNamePart(Value: Text): Text
    begin
        exit(ConvertStr(Value, FileNameInvalidCharsTok, FileNameReplacementCharsTok));
    end;
}
