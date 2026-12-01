namespace SdsDelivery.RoleCenter;

using SdsDelivery.Delivery;
using SdsDelivery.Documents;

table 50504 "SDS Activities Cue"
{
    Caption = 'SDS Activities Cue';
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
            CalcFormula = count("SDS Delivery" where(Status = const(Failed)));
            Editable = false;
        }
        field(3; "Queued Dispatches"; Integer)
        {
            Caption = 'Queued Dispatches';
            FieldClass = FlowField;
            CalcFormula = count("SDS Delivery" where(Status = const(Queued)));
            Editable = false;
        }
        field(4; "Expired SDS"; Integer)
        {
            Caption = 'Expired SDS';
            FieldClass = FlowField;
            CalcFormula = count("SDS Document" where(Status = const(Expired)));
            Editable = false;
        }
    }
    keys
    {
        key(PK; "Primary Key") { Clustered = true; }
    }
}
