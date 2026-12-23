namespace MsdsDispatch.Documents;

using Microsoft.Inventory.Item;

tableextension 50505 "MSDS Item Ext" extends Item
{
    fields
    {
        field(50500; "MSDS Required"; Boolean)
        {
            Caption = 'MSDS Required';
            DataClassification = CustomerContent;
        }
        field(50501; "MSDS Active Documents"; Integer)
        {
            Caption = 'MSDS Active Documents';
            FieldClass = FlowField;
            CalcFormula = count("MSDS Document" where("Item No." = field("No."), Status = const(Active)));
            Editable = false;
        }
    }
}
