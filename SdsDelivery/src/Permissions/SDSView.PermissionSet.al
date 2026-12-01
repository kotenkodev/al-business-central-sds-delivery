namespace SdsDelivery.Permissions;

using SdsDelivery.Delivery;
using SdsDelivery.Documents;
using SdsDelivery.RoleCenter;
using SdsDelivery.Setup;

permissionset 50541 "SDS VIEW"
{
    Assignable = true;
    Caption = 'SDS View';

    Permissions =
        tabledata "SDS Setup" = R,
        tabledata "SDS Document" = R,
        tabledata "SDS Delivery" = R,
        tabledata "SDS Delivery Line" = R,
        tabledata "SDS Activities Cue" = RI,
        table "SDS Activities Cue" = X,
        table "SDS Setup" = X,
        table "SDS Document" = X,
        table "SDS Delivery" = X,
        table "SDS Delivery Line" = X;
}
