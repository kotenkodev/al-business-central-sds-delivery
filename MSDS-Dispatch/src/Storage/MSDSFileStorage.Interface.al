namespace MsdsDispatch.Storage;

using MsdsDispatch.Documents;
using System.Utilities;

interface "MSDS File Storage"
{
    procedure Store(var SDSVersion: Record "MSDS SDS Version"; FileName: Text; var InStr: InStream);
    procedure Retrieve(SDSVersion: Record "MSDS SDS Version"; var TempBlob: Codeunit "Temp Blob");
    procedure Exists(SDSVersion: Record "MSDS SDS Version"): Boolean;
    procedure Remove(var SDSVersion: Record "MSDS SDS Version");
}
