namespace SdsDispatch.Documents;

using Microsoft.Inventory.Item;

tableextension 50505 "SDS Item Ext" extends Item
{
    fields
    {
        field(50500; "SDS Required"; Boolean)
        {
            Caption = 'SDS Required';
            DataClassification = CustomerContent;
        }
        field(50501; "SDS Active Documents"; Integer)
        {
            Caption = 'SDS Active Documents';
            FieldClass = FlowField;
            CalcFormula = count("SDS Document" where("Item No." = field("No."), Status = const(Active)));
            Editable = false;
        }
    }
}
