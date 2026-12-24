namespace MsdsDispatch.Test.Demo;

enum 50575 "MSDS Demo Result"
{
    Extensible = false;
    Caption = 'MSDS Demo Result';

    value(0; " ")
    {
        Caption = ' ', Locked = true;
    }
    value(1; Passed)
    {
        Caption = 'Passed';
    }
    value(2; Problem)
    {
        Caption = 'Problem';
    }
}
