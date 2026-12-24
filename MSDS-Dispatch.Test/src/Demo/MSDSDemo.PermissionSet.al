namespace MsdsDispatch.Test.Demo;

permissionset 50579 "MSDS DEMO"
{
    Assignable = true;
    Caption = 'MSDS Demo Data';
    Permissions =
        table "MSDS Demo Scenario" = X,
        tabledata "MSDS Demo Scenario" = RIMD,
        page "MSDS Demo Data" = X,
        codeunit "MSDS Demo Data" = X,
        codeunit "MSDS Demo Prepare" = X,
        codeunit "MSDS Demo Scenarios" = X,
        codeunit "MSDS Demo State" = X;
}
