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
        DocEntryNos: List of [Integer];
        FileNameByDocEntry: Dictionary of [Integer, Text[250]];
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
        Line.SetLoadFields("MSDS Document Entry No.", "File Name");
        if Line.FindSet() then
            repeat
                if not FileNameByDocEntry.ContainsKey(Line."MSDS Document Entry No.") then begin
                    DocEntryNos.Add(Line."MSDS Document Entry No.");
                    FileNameByDocEntry.Add(Line."MSDS Document Entry No.", Line."File Name");
                end;
            until Line.Next() = 0;

        AttachDocuments(DocEntryNos, FileNameByDocEntry, MSDSDocument, MSDSDocumentMgt, EmailMessage, TempBlob, InStr);

        if not Email.Send(EmailMessage, Enum::"Email Scenario"::Default) then begin
            ErrorText := GetLastErrorText();
            if ErrorText = '' then
                ErrorText := SendFailedErr;
            exit(false);
        end;

        exit(true);
    end;

    local procedure AttachDocuments(DocEntryNos: List of [Integer]; FileNameByDocEntry: Dictionary of [Integer, Text[250]]; var MSDSDocument: Record "MSDS Document"; var MSDSDocumentMgt: Codeunit "MSDS Document Mgt"; var EmailMessage: Codeunit "Email Message"; var TempBlob: Codeunit "Temp Blob"; var InStr: InStream)
    var
        FilterText: Text;
        DocEntryNo: Integer;
    begin
        if DocEntryNos.Count() = 0 then
            exit;

        foreach DocEntryNo in DocEntryNos do begin
            if FilterText <> '' then
                FilterText += '|';
            FilterText += Format(DocEntryNo);
        end;

        MSDSDocument.SetLoadFields("Entry No.", "Storage Type", "External File Path", "File Name");
        MSDSDocument.SetAutoCalcFields("File Content");
        MSDSDocument.SetFilter("Entry No.", FilterText);
        if MSDSDocument.FindSet() then
            repeat
                Clear(TempBlob);
                MSDSDocumentMgt.LoadFileToTempBlob(MSDSDocument, TempBlob);
                TempBlob.CreateInStream(InStr);
                EmailMessage.AddAttachment(FileNameByDocEntry.Get(MSDSDocument."Entry No."), 'application/pdf', InStr);
            until MSDSDocument.Next() = 0;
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
