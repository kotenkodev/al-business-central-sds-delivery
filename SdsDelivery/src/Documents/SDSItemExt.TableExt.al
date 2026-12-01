namespace SdsDelivery.Documents;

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
            CalcFormula = Count("SDS Document" WHERE("Item No." = FIELD("No."), "Status" = CONST(Active)));
            Editable = false;
        }
    }
}
