permissionset 50541 "SDS VIEW"
{
    Assignable = true;
    Caption = 'SDS View';

    Permissions =
        tabledata "SDS Setup" = R,
        tabledata "SDS Document" = R,
        table "SDS Setup" = X,
        table "SDS Document" = X;
}