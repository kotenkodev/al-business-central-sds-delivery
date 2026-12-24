namespace MsdsDispatch.Dispatch;

using Microsoft.Inventory.Item;
using MsdsDispatch.Documents;

table 50503 "MSDS Dispatch Line"
{
    // Posting an invoice creates the dispatch, so a user without an MSDS permission set needs these through our code only.
    InherentPermissions = riX;
    InherentEntitlements = riX;
    Caption = 'MSDS Dispatch Line';

    fields
    {
        field(1; "Dispatch Entry No."; Integer)
        {
            Caption = 'Dispatch Entry No.';
            DataClassification = SystemMetadata;
            TableRelation = "MSDS Dispatch"."Entry No.";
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
        field(4; "SDS Version Entry No."; Integer)
        {
            Caption = 'SDS Version Entry No.';
            TableRelation = "MSDS SDS Version"."Entry No.";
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
        field(7; "Line Status"; Enum "MSDS Line Status")
        {
            Caption = 'Line Status';
            DataClassification = SystemMetadata;
        }
        field(8; "Replaced Version No."; Code[20])
        {
            Caption = 'Replaced Version No.';
            DataClassification = SystemMetadata;
        }
        field(9; "SDS No."; Code[20])
        {
            Caption = 'SDS No.';
            TableRelation = "MSDS SDS"."No.";
            DataClassification = SystemMetadata;
            ValidateTableRelation = false;
        }
    }

    keys
    {
        key(PK; "Dispatch Entry No.", "Line No.") { Clustered = true; }
        key(ItemStatus; "Item No.", "Line Status") { }
        key(SDSStatus; "SDS No.", "Line Status") { }
    }
}
