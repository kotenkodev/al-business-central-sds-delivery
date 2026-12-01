namespace SdsDelivery.Storage;

using SdsDelivery.Documents;
using System.Utilities;

interface "SDS File Storage"
{
    procedure Store(var SDSDocument: Record "SDS Document"; FileName: Text; var InStr: InStream);
    procedure Retrieve(SDSDocument: Record "SDS Document"; var TempBlob: Codeunit "Temp Blob");
    procedure Exists(SDSDocument: Record "SDS Document"): Boolean;
    procedure Remove(var SDSDocument: Record "SDS Document");
}
