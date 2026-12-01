namespace SdsDelivery.Delivery;

using Microsoft.Inventory.Item;
using SdsDelivery.Documents;

table 50503 "SDS Delivery Line"
{
    Caption = 'SDS Delivery Line';

    fields
    {

        field(1; "Delivery Entry No."; Integer)
        {
            Caption = 'Delivery Entry No.';
            DataClassification = SystemMetadata;
            TableRelation = "SDS Delivery"."Entry No.";
        }

        field(2; "Line No."; Integer)
        {
            Caption = 'Line No.';
            DataClassification = SystemMetadata;
        }

        field(3; "Item No."; Code[20])
        {
            Caption = 'Item No.';
            TableRelation = Item."No.";
            DataClassification = SystemMetadata;
        }
        field(4; "SDS Document Entry No."; Integer)
        {
            Caption = 'SDS Document Entry No.';
            TableRelation = "SDS Document"."Entry No.";
            DataClassification = SystemMetadata;
            InitValue = 0;
            ValidateTableRelation = false;
        }
        field(5; "Version No."; Code[20])
        {
            Caption = 'Version No.';
            DataClassification = SystemMetadata;
        }
        field(6; "File Name"; Text[250])
        {
            Caption = 'File Name';
            DataClassification = SystemMetadata;
        }
        field(7; "Line Status"; enum "SDS Line Status")
        {
            Caption = 'Line Status';
            DataClassification = SystemMetadata;
        }
    }

    keys
    {
        key(PK; "Delivery Entry No.", "Line No.") { Clustered = true; }
    }
}
