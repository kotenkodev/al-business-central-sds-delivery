namespace MsdsDispatch.Permissions;

using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.RoleCenter;
using MsdsDispatch.Setup;

permissionset 50540 "MSDS ADMIN"
{
    Assignable = true;
    Caption = 'MSDS Admin';

    Permissions =
        tabledata "MSDS Setup" = RIMD,
        tabledata "MSDS Document" = RIMD,
        tabledata "MSDS Dispatch" = RIMD,
        tabledata "MSDS Dispatch Line" = RIMD,
        tabledata "MSDS Activities Cue" = RIMD,
        table "MSDS Activities Cue" = X,
        table "MSDS Setup" = X,
        table "MSDS Document" = X,
        table "MSDS Dispatch" = X,
        table "MSDS Dispatch Line" = X;
}
