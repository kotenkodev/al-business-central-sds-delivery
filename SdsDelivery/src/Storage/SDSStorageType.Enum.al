namespace SdsDelivery.Storage;

enum 50511 "SDS Storage Type" implements "SDS File Storage"
{
    Extensible = true;
    Caption = 'SDS Storage Type';

    value(0; Blob)
    {
        Caption = 'Blob';
        Implementation = "SDS File Storage" = "SDS Storage Blob";
    }
    value(1; External)
    {
        Caption = 'External';
        Implementation = "SDS File Storage" = "SDS Storage External";
    }
}
