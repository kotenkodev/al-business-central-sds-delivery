namespace SdsDispatch.Permissions;

using SdsDispatch.Dispatch;
using SdsDispatch.Documents;
using SdsDispatch.RoleCenter;
using SdsDispatch.Setup;

permissionset 50541 "SDS VIEW"
{
    Assignable = true;
    Caption = 'SDS View';

    Permissions =
        tabledata "SDS Setup" = R,
        tabledata "SDS Document" = R,
        tabledata "SDS Dispatch" = R,
        tabledata "SDS Dispatch Line" = R,
        tabledata "SDS Activities Cue" = RI,
        table "SDS Activities Cue" = X,
        table "SDS Setup" = X,
        table "SDS Document" = X,
        table "SDS Dispatch" = X,
        table "SDS Dispatch Line" = X;
}
