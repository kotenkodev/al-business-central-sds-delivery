namespace SdsDispatch.Dispatch;

using Microsoft.Inventory.Item;
using SdsDispatch.Documents;

table 50503 "SDS Dispatch Line"
{
    Caption = 'SDS Dispatch Line';

    fields
    {
        field(1; "Dispatch Entry No."; Integer)
        {
            Caption = 'Dispatch Entry No.';
            DataClassification = SystemMetadata;
            TableRelation = "SDS Dispatch"."Entry No.";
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
        field(7; "Line Status"; Enum "SDS Line Status")
        {
            Caption = 'Line Status';
            DataClassification = SystemMetadata;
        }
    }

    keys
    {
        key(PK; "Dispatch Entry No.", "Line No.") { Clustered = true; }
    }
}
