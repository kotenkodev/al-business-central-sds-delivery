namespace MsdsDispatch.Documents;

enum 50506 "MSDS Document Status"
{
    Extensible = false;
    Caption = 'MSDS Document Status';

    value(0; Draft)
    {
        Caption = 'Draft';
    }
    value(1; Active)
    {
        Caption = 'Active';
    }
    value(2; Superseded)
    {
        Caption = 'Superseded';
    }
    value(3; Expired)
    {
        Caption = 'Expired';
    }
}
