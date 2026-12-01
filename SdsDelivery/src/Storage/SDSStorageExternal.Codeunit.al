namespace SdsDelivery.Storage;

using SdsDelivery.Documents;
using System.Utilities;

codeunit 50539 "SDS Storage External" implements "SDS File Storage"
{
    var
        NotImplementedErr: Label 'External file storage is not implemented yet.', Comment = 'Error when External storage provider is selected.';

    procedure Store(var SDSDocument: Record "SDS Document"; FileName: Text; var InStr: InStream)
    begin
        Error(NotImplementedErr);
    end;

    procedure Retrieve(SDSDocument: Record "SDS Document"; var TempBlob: Codeunit "Temp Blob")
    begin
        Error(NotImplementedErr);
    end;

    procedure Exists(SDSDocument: Record "SDS Document"): Boolean
    begin
        Error(NotImplementedErr);
    end;

    procedure Remove(var SDSDocument: Record "SDS Document")
    begin
        Error(NotImplementedErr);
    end;
}
