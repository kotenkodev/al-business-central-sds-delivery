codeunit 50526 "SDS Sender Email" implements "SDS Sender"
{
    var
        NoRecipientErr: Label 'Recipient email is missing.', Comment = 'Error when SDS Delivery has no Recipient Email.';
        SendFailedErr: Label 'Failed to send SDS email.', Comment = 'Fallback error when Email.Send returns false without error text.';
        SubjectLbl: Label 'Safety Data Sheets for Invoice %1', Comment = '%1 = Sales Invoice No. or Update';
        UpdateSubjectLbl: Label 'Updated Safety Data Sheet', Comment = 'Email subject when Reason is Update.';
        BodyIntroLbl: Label '<p>Hello,</p><p>Please find attached the Safety Data Sheet(s) for your order/reference <b>%1</b>.</p><p>Best regards,<br/>SDS Delivery</p>', Comment = '%1 = Sales Invoice No. or Item reference';

    procedure Send(var Delivery: Record "SDS Delivery"; var ErrorText: Text): Boolean
    var
        Line: Record "SDS Delivery Line";
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        EmailMessage: Codeunit "Email Message";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        SubjectText: Text;
    begin
        ErrorText := '';
        if Delivery."Recipient Email" = '' then begin
            ErrorText := NoRecipientErr;
            exit(false);
        end;

        if Delivery.Reason = Delivery.Reason::Update then
            SubjectText := UpdateSubjectLbl
        else
            SubjectText := StrSubstNo(SubjectLbl, Delivery."Sales Invoice No.");

        EmailMessage.Create(Delivery."Recipient Email", SubjectText, BuildBody(Delivery), true);

        Line.SetRange("Delivery Entry No.", Delivery."Entry No.");
        Line.SetRange("Line Status", Line."Line Status"::Ready);
        if Line.FindSet() then
            repeat
                SDSDocument.Get(Line."SDS Document Entry No.");
                SDSDocumentMgt.LoadFileToTempBlob(SDSDocument, TempBlob);
                TempBlob.CreateInStream(InStr);
                EmailMessage.AddAttachment(Line."File Name", 'application/pdf', InStr);
            until Line.Next() = 0;

        if not TrySendEmail(EmailMessage) then begin
            ErrorText := GetLastErrorText();
            if ErrorText = '' then
                ErrorText := SendFailedErr;
            exit(false);
        end;

        exit(true);
    end;

    [TryFunction]
    local procedure TrySendEmail(var EmailMessage: Codeunit "Email Message")
    var
        Email: Codeunit Email;
    begin
        if not Email.Send(EmailMessage, Enum::"Email Scenario"::Default) then
            Error(SendFailedErr);
    end;

    local procedure BuildBody(Delivery: Record "SDS Delivery"): Text
    var
        ReferenceText: Text;
    begin
        if Delivery."Sales Invoice No." <> '' then
            ReferenceText := Delivery."Sales Invoice No."
        else
            ReferenceText := Format(Delivery."Entry No.");
        exit(StrSubstNo(BodyIntroLbl, ReferenceText));
    end;
}
