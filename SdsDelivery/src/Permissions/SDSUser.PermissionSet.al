permissionset 50542 "SDS USER"
{
    Assignable = true;
    Caption = 'SDS User';

    Permissions =
        tabledata "SDS Setup" = R,
        tabledata "SDS Document" = R,
        tabledata "SDS Delivery" = RIM,
        tabledata "SDS Delivery Line" = RIM,
        table "SDS Setup" = X,
        table "SDS Document" = X,
        table "SDS Delivery" = X,
        table "SDS Delivery Line" = X;
}
