namespace SdsDispatch.Senders;

using SdsDispatch.Dispatch;
using SdsDispatch.Documents;
using System.Email;
using System.Utilities;

codeunit 50526 "SDS Sender Email" implements "SDS Sender"
{
    var
        NoRecipientErr: Label 'Recipient email is missing.', Comment = 'Error when SDS Dispatch has no Recipient Email.';
        SendFailedErr: Label 'Failed to send SDS email.', Comment = 'Fallback error when Email.Send returns false without error text.';
        SubjectLbl: Label 'Safety Data Sheets for Invoice %1', Comment = '%1 = Sales Invoice No.';
        UpdateSubjectLbl: Label 'Updated Safety Data Sheet', Comment = 'Email subject when Reason is Update.';
        BodyIntroLbl: Label '<p>Hello,</p><p>Please find attached the Safety Data Sheet(s) for your order/reference <b>%1</b>.</p><p>Best regards,<br/>SDS Dispatch</p>', Comment = '%1 = Sales Invoice No., or the dispatch entry no. for updates';

    procedure Send(var Dispatch: Record "SDS Dispatch"; var ErrorText: Text): Boolean
    var
        Line: Record "SDS Dispatch Line";
        SDSDocument: Record "SDS Document";
        Email: Codeunit Email;
        EmailMessage: Codeunit "Email Message";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        SubjectText: Text;
    begin
        ErrorText := '';
        if Dispatch."Recipient Email" = '' then begin
            ErrorText := NoRecipientErr;
            exit(false);
        end;

        if Dispatch.Reason = Dispatch.Reason::Update then
            SubjectText := UpdateSubjectLbl
        else
            SubjectText := StrSubstNo(SubjectLbl, Dispatch."Sales Invoice No.");

        EmailMessage.Create(Dispatch."Recipient Email", SubjectText, BuildBody(Dispatch), true);

        Line.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        Line.SetRange("Line Status", Line."Line Status"::Ready);
        if Line.FindSet() then
            repeat
                SDSDocument.Get(Line."SDS Document Entry No.");
                SDSDocumentMgt.LoadFileToTempBlob(SDSDocument, TempBlob);
                TempBlob.CreateInStream(InStr);
                EmailMessage.AddAttachment(Line."File Name", 'application/pdf', InStr);
            until Line.Next() = 0;

        if not Email.Send(EmailMessage, Enum::"Email Scenario"::Default) then begin
            ErrorText := GetLastErrorText();
            if ErrorText = '' then
                ErrorText := SendFailedErr;
            exit(false);
        end;

        exit(true);
    end;

    local procedure BuildBody(Dispatch: Record "SDS Dispatch"): Text
    var
        ReferenceText: Text;
    begin
        if Dispatch."Sales Invoice No." <> '' then
            ReferenceText := Dispatch."Sales Invoice No."
        else
            ReferenceText := Format(Dispatch."Entry No.");
        exit(StrSubstNo(BodyIntroLbl, ReferenceText));
    end;
}
