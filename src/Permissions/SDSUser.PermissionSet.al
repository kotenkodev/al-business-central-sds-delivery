permissionset 50542 "SDS USER"
{
    Assignable = true;
    Caption = 'SDS User';

    Permissions =
        tabledata "SDS Setup" = R,
        tabledata "SDS Document" = R,
        tabledata "SDS Delivery" = R,
        tabledata "SDS Delivery Line" = R,
        table "SDS Setup" = X,
        table "SDS Document" = X,
        table "SDS Delivery" = X,
        table "SDS Delivery Line" = X;
}
