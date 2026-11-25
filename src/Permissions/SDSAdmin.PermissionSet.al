permissionset 50540 "SDS ADMIN"
{
    Assignable = true;
    Caption = 'SDS Admin';

    Permissions =
        tabledata "SDS Setup" = RIMD,
        tabledata "SDS Document" = RIMD,
        table "SDS Setup" = X,
        table "SDS Document" = X;
}