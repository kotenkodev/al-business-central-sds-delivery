namespace SdsDelivery.Permissions;

using SdsDelivery.Delivery;
using SdsDelivery.Documents;
using SdsDelivery.RoleCenter;
using SdsDelivery.Setup;

permissionset 50540 "SDS ADMIN"
{
    Assignable = true;
    Caption = 'SDS Admin';

    Permissions =
        tabledata "SDS Setup" = RIMD,
        tabledata "SDS Document" = RIMD,
        tabledata "SDS Delivery" = RIMD,
        tabledata "SDS Delivery Line" = RIMD,
        tabledata "SDS Activities Cue" = RIMD,
        table "SDS Activities Cue" = X,
        table "SDS Setup" = X,
        table "SDS Document" = X,
        table "SDS Delivery" = X,
        table "SDS Delivery Line" = X;
}
