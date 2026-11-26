codeunit 50539 "SDS Storage External" implements "SDS File Storage"
{
    procedure Store(var SDSDocument: Record "SDS Document"; FileName: Text; var InStr: InStream)
    begin
    end;

    procedure Retrieve(SDSDocument: Record "SDS Document"; var TempBlob: Codeunit "Temp Blob")
    begin
    end;

    procedure Exists(SDSDocument: Record "SDS Document"): Boolean
    begin
        exit(false);
    end;

    procedure Remove(var SDSDocument: Record "SDS Document")
    begin
    end;
}
