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

    procedure Send(var Dispatch: Record "MSDS Dispatch"; var ErrorText: Text): Boolean
    var
        Email: Codeunit Email;
        EmailMessage: Codeunit "Email Message";
    begin
        ErrorText := '';
        if Dispatch."Recipient Email" = '' then begin
            ErrorText := NoRecipientErr;
            exit(false);
        end;

        CreateMessage(Dispatch, EmailMessage);

        if not Email.Send(EmailMessage, Enum::"Email Scenario"::Default) then begin
            ErrorText := GetLastErrorText();
            if ErrorText = '' then
                ErrorText := SendFailedErr;
            exit(false);
        end;

        exit(true);
    end;

    /// <summary>
    /// Creates the email with one attachment for each SDS version, also when several items share the version.
    /// </summary>
    procedure CreateMessage(Dispatch: Record "MSDS Dispatch"; var EmailMessage: Codeunit "Email Message")
    var
        Line: Record "MSDS Dispatch Line";
        MSDSEmailBuilder: Codeunit "MSDS Email Builder";
        DocEntryNos: List of [Integer];
        FileNameByDocEntry: Dictionary of [Integer, Text[250]];
        SubjectText: Text;
        BodyText: Text;
    begin
        MSDSEmailBuilder.Build(Dispatch, SubjectText, BodyText);
        EmailMessage.Create(Dispatch."Recipient Email", SubjectText, BodyText, true);

        Line.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        Line.SetRange("Line Status", Line."Line Status"::Ready);
        Line.SetLoadFields("SDS Version Entry No.", "SDS No.", "Version No.");
        if Line.FindSet() then
            repeat
                if not FileNameByDocEntry.ContainsKey(Line."SDS Version Entry No.") then begin
                    DocEntryNos.Add(Line."SDS Version Entry No.");
                    FileNameByDocEntry.Add(Line."SDS Version Entry No.", CopyStr(MSDSEmailBuilder.GetAttachmentName(Line, Dispatch."Language Code"), 1, 250));
                end;
            until Line.Next() = 0;

        AttachDocuments(DocEntryNos, FileNameByDocEntry, EmailMessage);
    end;

    local procedure AttachDocuments(DocEntryNos: List of [Integer]; FileNameByDocEntry: Dictionary of [Integer, Text[250]]; var EmailMessage: Codeunit "Email Message")
    var
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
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

        SDSVersion.SetLoadFields("Entry No.", "Storage Type", "External File Path", "File Name");
        SDSVersion.SetAutoCalcFields("File Content");
        SDSVersion.SetFilter("Entry No.", FilterText);
        if SDSVersion.FindSet() then
            repeat
                Clear(TempBlob);
                MSDSDocumentMgt.LoadFileToTempBlob(SDSVersion, TempBlob);
                TempBlob.CreateInStream(InStr);
                EmailMessage.AddAttachment(FileNameByDocEntry.Get(SDSVersion."Entry No."), 'application/pdf', InStr);
            until SDSVersion.Next() = 0;
    end;
}
