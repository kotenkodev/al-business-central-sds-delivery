namespace MsdsDispatch.Permissions;

using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.RoleCenter;
using MsdsDispatch.Setup;

permissionset 50541 "MSDS VIEW"
{
    Assignable = true;
    Caption = 'MSDS View';

    Permissions =
        tabledata "MSDS Setup" = R,
        tabledata "MSDS Document" = R,
        tabledata "MSDS Dispatch" = R,
        tabledata "MSDS Dispatch Line" = R,
        tabledata "MSDS Activities Cue" = RI,
        table "MSDS Activities Cue" = X,
        table "MSDS Setup" = X,
        table "MSDS Document" = X,
        table "MSDS Dispatch" = X,
        table "MSDS Dispatch Line" = X;
}
