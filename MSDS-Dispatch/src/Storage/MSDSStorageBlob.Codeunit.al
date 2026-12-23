namespace MsdsDispatch.Storage;

using MsdsDispatch.Documents;
using System.Utilities;

codeunit 50538 "MSDS Storage Blob" implements "MSDS File Storage"
{
    var
        NoContentErr: Label 'Document %1 has no content.', Comment = '%1 = MSDS document entry number';

    procedure Store(var MSDSDocument: Record "MSDS Document"; FileName: Text; var InStr: InStream)
    var
        OutStr: OutStream;
    begin
        MSDSDocument."File Content".CreateOutStream(OutStr);
        CopyStream(OutStr, InStr);
        MSDSDocument."File Name" := CopyStr(FileName, 1, MaxStrLen(MSDSDocument."File Name"));
        MSDSDocument."External File Path" := '';
        MSDSDocument.Modify();
    end;

    procedure Retrieve(MSDSDocument: Record "MSDS Document"; var TempBlob: Codeunit "Temp Blob")
    var
        InStr: InStream;
        OutStr: OutStream;
    begin
        if not MSDSDocument."File Content".HasValue() then
            MSDSDocument.CalcFields("File Content");

        if not MSDSDocument."File Content".HasValue() then
            Error(NoContentErr, MSDSDocument."Entry No.");

        MSDSDocument."File Content".CreateInStream(InStr);
        TempBlob.CreateOutStream(OutStr);
        CopyStream(OutStr, InStr);
    end;

    procedure Exists(MSDSDocument: Record "MSDS Document"): Boolean
    begin
        if not MSDSDocument."File Content".HasValue() then
            MSDSDocument.CalcFields("File Content");
        exit(MSDSDocument."File Content".HasValue());
    end;

    procedure Remove(var MSDSDocument: Record "MSDS Document")
    begin
        Clear(MSDSDocument."File Content");
        MSDSDocument."File Name" := '';
    end;
}
