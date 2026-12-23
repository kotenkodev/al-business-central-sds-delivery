namespace MsdsDispatch.Storage;

using MsdsDispatch.Documents;
using System.Utilities;

interface "MSDS File Storage"
{
    procedure Store(var MSDSDocument: Record "MSDS Document"; FileName: Text; var InStr: InStream);
    procedure Retrieve(MSDSDocument: Record "MSDS Document"; var TempBlob: Codeunit "Temp Blob");
    procedure Exists(MSDSDocument: Record "MSDS Document"): Boolean;
    procedure Remove(var MSDSDocument: Record "MSDS Document");
}
