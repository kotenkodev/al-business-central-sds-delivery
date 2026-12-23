namespace SdsDispatch.Permissions;

using SdsDispatch.Dispatch;
using SdsDispatch.Documents;
using SdsDispatch.RoleCenter;
using SdsDispatch.Setup;

permissionset 50540 "SDS ADMIN"
{
    Assignable = true;
    Caption = 'SDS Admin';

    Permissions =
        tabledata "SDS Setup" = RIMD,
        tabledata "SDS Document" = RIMD,
        tabledata "SDS Dispatch" = RIMD,
        tabledata "SDS Dispatch Line" = RIMD,
        tabledata "SDS Activities Cue" = RIMD,
        table "SDS Activities Cue" = X,
        table "SDS Setup" = X,
        table "SDS Document" = X,
        table "SDS Dispatch" = X,
        table "SDS Dispatch Line" = X;
}
