namespace MsdsDispatch.Test.Tests;

using System.TestLibraries.Security.AccessControl;

/// <summary>
/// Lets a test run under the permission sets of another user. It gives no access to the objects of the main app.
/// </summary>
permissionset 50581 "MSDS TEST RUN"
{
    Assignable = false;
    Caption = 'MSDS Test Run', Locked = true;

    Permissions =
        codeunit "MSDS Test Permissions" = X,
        codeunit "Permissions Mock" = X;
}
