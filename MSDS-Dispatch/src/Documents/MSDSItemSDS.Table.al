namespace MsdsDispatch.Documents;

using Microsoft.Inventory.Item;

/// <summary>
/// Which Safety Data Sheets an item needs. One SDS can cover several items, and one item can need several SDS.
/// </summary>
table 50519 "MSDS Item SDS"
{
    // Posting an invoice creates the dispatch, so a user without an MSDS permission set needs these through our code only.
    InherentPermissions = rX;
    InherentEntitlements = rX;
    Caption = 'Item SDS';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Item No."; Code[20])
        {
            Caption = 'Item No.';
            TableRelation = Item;
            NotBlank = true;
        }
        field(2; "SDS No."; Code[20])
        {
            Caption = 'SDS No.';
            TableRelation = "MSDS SDS";
            NotBlank = true;
        }
        field(3; "Item Description"; Text[100])
        {
            Caption = 'Item Description';
            FieldClass = FlowField;
            CalcFormula = lookup(Item.Description where("No." = field("Item No.")));
            Editable = false;
        }
        field(4; "SDS Name"; Text[100])
        {
            Caption = 'SDS Name';
            FieldClass = FlowField;
            CalcFormula = lookup("MSDS SDS".Name where("No." = field("SDS No.")));
            Editable = false;
        }
        field(5; "Active Versions"; Integer)
        {
            Caption = 'Active Versions';
            FieldClass = FlowField;
            CalcFormula = count("MSDS SDS Version" where("SDS No." = field("SDS No."), Status = const(Active)));
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Item No.", "SDS No.") { Clustered = true; }
        key(SDSNo; "SDS No.") { }
    }
}
