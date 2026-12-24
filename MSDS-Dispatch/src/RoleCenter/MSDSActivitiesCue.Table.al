namespace MsdsDispatch.RoleCenter;

using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;

table 50504 "MSDS Activities Cue"
{
    Caption = 'MSDS Activities Cue';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
        }
        field(2; "Failed Dispatches"; Integer)
        {
            Caption = 'Failed Dispatches';
            FieldClass = FlowField;
            CalcFormula = count("MSDS Dispatch" where(Status = const(Failed)));
            Editable = false;
        }
        field(3; "Queued Dispatches"; Integer)
        {
            Caption = 'Queued Dispatches';
            FieldClass = FlowField;
            CalcFormula = count("MSDS Dispatch" where(Status = const(Queued)));
            Editable = false;
        }
        field(4; "Expired MSDS"; Integer)
        {
            Caption = 'Expired MSDS';
            FieldClass = FlowField;
            CalcFormula = count("MSDS SDS Version" where(Status = const(Expired)));
            Editable = false;
        }
    }
    keys
    {
        key(PK; "Primary Key") { Clustered = true; }
    }
}
