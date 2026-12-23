namespace MsdsDispatch.Storage;

enum 50511 "MSDS Storage Type" implements "MSDS File Storage"
{
    Extensible = true;
    Caption = 'MSDS Storage Type';

    value(0; Blob)
    {
        Caption = 'Blob';
        Implementation = "MSDS File Storage" = "MSDS Storage Blob";
    }
    value(1; External)
    {
        Caption = 'External';
        Implementation = "MSDS File Storage" = "MSDS Storage External";
    }
    value(2; AzureBlob)
    {
        Caption = 'Azure Blob';
        Implementation = "MSDS File Storage" = "MSDS Storage Azure Blob";
    }
}
