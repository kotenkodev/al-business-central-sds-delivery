namespace MsdsDispatch.Test.Demo;

table 50573 "MSDS Demo Scenario"
{
    Caption = 'MSDS Demo Scenario';
    DataClassification = SystemMetadata;

    fields
    {
        field(1; "Code"; Code[10])
        {
            Caption = 'Code';
        }
        field(2; "Area"; Text[50])
        {
            Caption = 'Area';
        }
        field(3; Name; Text[100])
        {
            Caption = 'Name';
        }
        field(4; Description; Text[500])
        {
            Caption = 'Description';
        }
        field(5; Steps; Text[2048])
        {
            Caption = 'Steps';
        }
        field(6; "Expected Result"; Text[2048])
        {
            Caption = 'Expected Result';
        }
        field(7; Result; Enum "MSDS Demo Result")
        {
            Caption = 'Result';

            trigger OnValidate()
            begin
                if Result = Result::" " then
                    "Checked At" := 0DT
                else
                    "Checked At" := CurrentDateTime();
            end;
        }
        field(8; Note; Text[250])
        {
            Caption = 'Note';
        }
        field(9; "Checked At"; DateTime)
        {
            Caption = 'Checked At';
        }
    }

    keys
    {
        key(PK; "Code")
        {
            Clustered = true;
        }
    }
}
