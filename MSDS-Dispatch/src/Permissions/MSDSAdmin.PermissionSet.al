namespace MsdsDispatch.Permissions;

using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.RoleCenter;
using MsdsDispatch.Senders;
using MsdsDispatch.Setup;
using MsdsDispatch.Storage;

permissionset 50540 "MSDS ADMIN"
{
    Assignable = true;
    Caption = 'MSDS Admin';

    Permissions =
        tabledata "MSDS Activities Cue" = RIMD,
        tabledata "MSDS Dispatch" = RIMD,
        tabledata "MSDS Dispatch Line" = RIMD,
        tabledata "MSDS Document" = RIMD,
        tabledata "MSDS Setup" = RIMD,
        table "MSDS Activities Cue" = X,
        table "MSDS Dispatch" = X,
        table "MSDS Dispatch Line" = X,
        table "MSDS Document" = X,
        table "MSDS Setup" = X,
        page "MSDS Activities" = X,
        page "MSDS Dispatch Card" = X,
        page "MSDS Dispatch Lines" = X,
        page "MSDS Dispatch List" = X,
        page "MSDS Document Card" = X,
        page "MSDS Document List" = X,
        page "MSDS Previous Versions" = X,
        page "MSDS Setup Card" = X,
        codeunit "MSDS Customer History" = X,
        codeunit "MSDS Dispatch Mgt" = X,
        codeunit "MSDS Dispatch Processor" = X,
        codeunit "MSDS Document Mgt" = X,
        codeunit "MSDS Email Builder" = X,
        codeunit "MSDS Expiry Check" = X,
        codeunit "MSDS Install" = X,
        codeunit "MSDS Process Dispatch" = X,
        codeunit "MSDS Sales Subscribers" = X,
        codeunit "MSDS Sender Email" = X,
        codeunit "MSDS Storage Azure Blob" = X,
        codeunit "MSDS Storage Blob" = X,
        codeunit "MSDS Storage External" = X,
        codeunit "MSDS Telemetry" = X,
        query "MSDS Invoice MSDS Items" = X,
        query "MSDS Item Customer History" = X,
        query "MSDS Received Documents" = X;
}
