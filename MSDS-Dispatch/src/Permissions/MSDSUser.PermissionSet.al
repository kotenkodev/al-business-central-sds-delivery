namespace MsdsDispatch.Permissions;

using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.RoleCenter;
using MsdsDispatch.Setup;

permissionset 50542 "MSDS USER"
{
    Assignable = true;
    Caption = 'MSDS User';

    Permissions =
        tabledata "MSDS Setup" = R,
        tabledata "MSDS Document" = R,
        tabledata "MSDS Dispatch" = RIM,
        tabledata "MSDS Dispatch Line" = RIM,
        tabledata "MSDS Activities Cue" = RI,
        table "MSDS Activities Cue" = X,
        table "MSDS Setup" = X,
        table "MSDS Document" = X,
        table "MSDS Dispatch" = X,
        table "MSDS Dispatch Line" = X;
}
