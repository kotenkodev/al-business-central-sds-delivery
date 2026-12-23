namespace MsdsDispatch.Storage;

using MsdsDispatch.Documents;
using System.Utilities;

codeunit 50539 "MSDS Storage External" implements "MSDS File Storage"
{
    var
        NotImplementedErr: Label 'External file storage is not implemented yet.', Comment = 'Error when External storage provider is selected.';

    procedure Store(var MSDSDocument: Record "MSDS Document"; FileName: Text; var InStr: InStream)
    begin
        Error(NotImplementedErr);
    end;

    procedure Retrieve(MSDSDocument: Record "MSDS Document"; var TempBlob: Codeunit "Temp Blob")
    begin
        Error(NotImplementedErr);
    end;

    procedure Exists(MSDSDocument: Record "MSDS Document"): Boolean
    begin
        Error(NotImplementedErr);
    end;

    procedure Remove(var MSDSDocument: Record "MSDS Document")
    begin
        Error(NotImplementedErr);
    end;
}
