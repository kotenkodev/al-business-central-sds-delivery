permissionset 50542 "SDS USER"
{
    Assignable = true;
    Caption = 'SDS User';

    Permissions =
        tabledata "SDS Setup" = R,
        tabledata "SDS Document" = R,
        table "SDS Setup" = X,
        table "SDS Document" = X;
}