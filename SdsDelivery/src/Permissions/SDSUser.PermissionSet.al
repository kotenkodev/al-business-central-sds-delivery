namespace SdsDelivery.Permissions;

using SdsDelivery.Delivery;
using SdsDelivery.Documents;
using SdsDelivery.RoleCenter;
using SdsDelivery.Setup;

permissionset 50542 "SDS USER"
{
    Assignable = true;
    Caption = 'SDS User';

    Permissions =
        tabledata "SDS Setup" = R,
        tabledata "SDS Document" = R,
        tabledata "SDS Delivery" = RIM,
        tabledata "SDS Delivery Line" = RIM,
        tabledata "SDS Activities Cue" = RI,
        table "SDS Activities Cue" = X,
        table "SDS Setup" = X,
        table "SDS Document" = X,
        table "SDS Delivery" = X,
        table "SDS Delivery Line" = X;
}
