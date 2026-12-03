namespace SdsDelivery.Storage;

using SdsDelivery.Documents;
using System.Utilities;

codeunit 50538 "SDS Storage Blob" implements "SDS File Storage"
{
    var
        NoContentErr: Label 'Document %1 has no content.', Comment = '%1 = SDS document entry number';

    procedure Store(var SDSDocument: Record "SDS Document"; FileName: Text; var InStr: InStream)
    var
        OutStr: OutStream;

    begin
        SDSDocument."File Content".CreateOutStream(OutStr);
        CopyStream(OutStr, InStr);
        SDSDocument."File Name" := CopyStr(FileName, 1, MaxStrLen(SDSDocument."File Name"));
        SDSDocument."External File Path" := '';
        SDSDocument.Modify();
    end;

    procedure Retrieve(SDSDocument: Record "SDS Document"; var TempBlob: Codeunit "Temp Blob")
    var
        InStr: InStream;
        OutStr: OutStream;
    begin
        SDSDocument.CalcFields("File Content");

        if not SDSDocument."File Content".HasValue() then
            Error(NoContentErr, SDSDocument."Entry No.");

        SDSDocument."File Content".CreateInStream(InStr);
        TempBlob.CreateOutStream(OutStr);
        CopyStream(OutStr, InStr);
    end;

    procedure Exists(SDSDocument: Record "SDS Document"): Boolean
    begin
        SDSDocument.CalcFields("File Content");
        exit(SDSDocument."File Content".HasValue());
    end;

    procedure Remove(var SDSDocument: Record "SDS Document")
    begin
        Clear(SDSDocument."File Content");
        SDSDocument."File Name" := '';
    end;
}
