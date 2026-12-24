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
        field(50501; "MSDS SDS Count"; Integer)
        {
            Caption = 'Safety Data Sheets';
            FieldClass = FlowField;
            CalcFormula = count("MSDS Item SDS" where("Item No." = field("No.")));
            Editable = false;
        }
    }
}
