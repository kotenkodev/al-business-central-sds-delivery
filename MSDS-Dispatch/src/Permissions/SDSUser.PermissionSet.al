namespace SdsDispatch.Permissions;

using SdsDispatch.Dispatch;
using SdsDispatch.Documents;
using SdsDispatch.RoleCenter;
using SdsDispatch.Setup;

permissionset 50542 "SDS USER"
{
    Assignable = true;
    Caption = 'SDS User';

    Permissions =
        tabledata "SDS Setup" = R,
        tabledata "SDS Document" = R,
        tabledata "SDS Dispatch" = RIM,
        tabledata "SDS Dispatch Line" = RIM,
        tabledata "SDS Activities Cue" = RI,
        table "SDS Activities Cue" = X,
        table "SDS Setup" = X,
        table "SDS Document" = X,
        table "SDS Dispatch" = X,
        table "SDS Dispatch Line" = X;
}
