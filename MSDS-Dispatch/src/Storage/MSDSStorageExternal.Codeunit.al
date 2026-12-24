namespace MsdsDispatch.Storage;

using MsdsDispatch.Documents;
using System.Utilities;

codeunit 50539 "MSDS Storage External" implements "MSDS File Storage"
{
    var
        NotImplementedErr: Label 'External file storage is not implemented yet.', Comment = 'Error when External storage provider is selected.';

    procedure Store(var SDSVersion: Record "MSDS SDS Version"; FileName: Text; var InStr: InStream)
    begin
        Error(NotImplementedErr);
    end;

    procedure Retrieve(SDSVersion: Record "MSDS SDS Version"; var TempBlob: Codeunit "Temp Blob")
    begin
        Error(NotImplementedErr);
    end;

    procedure Exists(SDSVersion: Record "MSDS SDS Version"): Boolean
    begin
        Error(NotImplementedErr);
    end;

    procedure Remove(var SDSVersion: Record "MSDS SDS Version")
    begin
        Error(NotImplementedErr);
    end;
}
