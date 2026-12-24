namespace MsdsDispatch.Storage;

using MsdsDispatch.Documents;
using System.Utilities;

codeunit 50538 "MSDS Storage Blob" implements "MSDS File Storage"
{
    var
        NoContentErr: Label 'Document %1 has no content.', Comment = '%1 = MSDS document entry number';

    procedure Store(var SDSVersion: Record "MSDS SDS Version"; FileName: Text; var InStr: InStream)
    var
        OutStr: OutStream;
    begin
        SDSVersion."File Content".CreateOutStream(OutStr);
        CopyStream(OutStr, InStr);
        SDSVersion."File Name" := CopyStr(FileName, 1, MaxStrLen(SDSVersion."File Name"));
        SDSVersion."External File Path" := '';
        SDSVersion.Modify();
    end;

    procedure Retrieve(SDSVersion: Record "MSDS SDS Version"; var TempBlob: Codeunit "Temp Blob")
    var
        InStr: InStream;
        OutStr: OutStream;
    begin
        if not SDSVersion."File Content".HasValue() then
            SDSVersion.CalcFields("File Content");

        if not SDSVersion."File Content".HasValue() then
            Error(NoContentErr, SDSVersion."Entry No.");

        SDSVersion."File Content".CreateInStream(InStr);
        TempBlob.CreateOutStream(OutStr);
        CopyStream(OutStr, InStr);
    end;

    procedure Exists(SDSVersion: Record "MSDS SDS Version"): Boolean
    begin
        if not SDSVersion."File Content".HasValue() then
            SDSVersion.CalcFields("File Content");
        exit(SDSVersion."File Content".HasValue());
    end;

    procedure Remove(var SDSVersion: Record "MSDS SDS Version")
    begin
        Clear(SDSVersion."File Content");
        SDSVersion."File Name" := '';
    end;
}
