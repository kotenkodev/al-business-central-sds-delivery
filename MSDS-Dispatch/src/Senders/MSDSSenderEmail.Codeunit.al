namespace MsdsDispatch.Senders;

using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.Email;
using System.Utilities;

codeunit 50526 "MSDS Sender Email" implements "MSDS Sender"
{
    var
        NoRecipientErr: Label 'Recipient email is missing.', Comment = 'Error when MSDS Dispatch has no Recipient Email.';
        SendFailedErr: Label 'Failed to send MSDS email.', Comment = 'Fallback error when Email.Send returns false without error text.';
        SubjectLbl: Label 'Safety Data Sheets for %1', Comment = '%1 = Sales order no., or the posted sales invoice no. when there is no order';
        UpdateSubjectLbl: Label 'Updated Safety Data Sheet', Comment = 'Email subject when Reason is Update.';
        BodyIntroLbl: Label '<p>Hello,</p><p>Please find attached the Safety Data Sheet(s) for your order/reference <b>%1</b>.</p><p>Best regards,<br/>MSDS Dispatch</p>', Comment = '%1 = Sales order no., the posted sales invoice no. when there is no order, or the dispatch entry no. for updates';

    procedure Send(var Dispatch: Record "MSDS Dispatch"; var ErrorText: Text): Boolean
    var
        Line: Record "MSDS Dispatch Line";
        MSDSDocument: Record "MSDS Document";
        Email: Codeunit Email;
        EmailMessage: Codeunit "Email Message";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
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
            SubjectText := StrSubstNo(SubjectLbl, GetReference(Dispatch));

        EmailMessage.Create(Dispatch."Recipient Email", SubjectText, BuildBody(Dispatch), true);

        Line.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        Line.SetRange("Line Status", Line."Line Status"::Ready);
        if Line.FindSet() then
            repeat
                MSDSDocument.Get(Line."MSDS Document Entry No.");
                MSDSDocumentMgt.LoadFileToTempBlob(MSDSDocument, TempBlob);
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

    local procedure BuildBody(Dispatch: Record "MSDS Dispatch"): Text
    begin
        exit(StrSubstNo(BodyIntroLbl, GetReference(Dispatch)));
    end;

    local procedure GetReference(Dispatch: Record "MSDS Dispatch"): Text
    begin
        if Dispatch."Order No." <> '' then
            exit(Dispatch."Order No.");
        if Dispatch."Sales Invoice No." <> '' then
            exit(Dispatch."Sales Invoice No.");
        exit(Format(Dispatch."Entry No."));
    end;
}
