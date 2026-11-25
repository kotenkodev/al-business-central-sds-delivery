table 50501 "SDS Document"
{
    Caption = 'SDS Document';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            DataClassification = SystemMetadata;
            AutoIncrement = true;
        }
        field(2; "Item No."; Code[20])
        {
            Caption = 'Item No.';
            DataClassification = CustomerContent;
            TableRelation = Item."No.";
            NotBlank = true;
        }
        field(3; "Item Description"; Text[100])
        {
            Caption = 'Item Description';
            FieldClass = FlowField;
            CalcFormula = Lookup(Item.Description WHERE("No." = FIELD("Item No.")));
            Editable = false;
        }
        field(4; "Language Code"; Code[10])
        {
            Caption = 'Language Code';
            TableRelation = "Language";
            NotBlank = true;
        }
        field(5; "Version No."; Code[20])
        {
            Caption = 'Version No.';
            NotBlank = true;
        }
        field(6; "Revision Date"; Date)
        {
            Caption = 'Revision Date';

            trigger OnValidate()
            begin
                if ("Revision Date" <> 0D) and ("Revision Date" > Today()) then
                    Error(RevisionDateInFutureErr);
            end;
        }
        field(7; "Valid Until"; Date)
        {
            Caption = 'Valid Until';

            trigger OnValidate()
            begin
                if ("Valid Until" <> 0D) and ("Revision Date" <> 0D) and ("Valid Until" < "Revision Date") then
                    Error(ValidUntilBeforeRevisionDateErr);
            end;
        }
        field(8; "Status"; Enum "SDS Document Status")
        {
            Caption = 'Status';
            InitValue = Draft;
            Editable = false;
        }
        field(9; "File Name"; Text[250])
        {
            Caption = 'File Name';
        }
        field(10; "File Content"; Blob)
        {
            Caption = 'File Content';
        }
        // field(11; "Storage Type"; Enum "SDS Storage Type")
        // {
        //     Caption = 'Storage Type';
        //     Editable = false;
        // }
        field(12; "Storage Reference"; Text[250])
        {
            Caption = 'Storage Reference';
        }
    }


    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
        key(ItemLanguageStatus; "Item No.", "Language Code", Status) { }
        key(StatusValidUntil; Status, "Valid Until") { }
    }

    var
        RevisionDateInFutureErr: Label 'Revision Date cannot be in the future.', Comment = 'Error when the revision date is later than today';
        ValidUntilBeforeRevisionDateErr: Label 'Valid Until date cannot be before the Revision Date.', Comment = 'Error when the valid until date is earlier than the revision date.';

    trigger OnInsert()
    begin
        Status := Status::Draft;
    end;

    trigger OnDelete()
    begin
        if Status <> Status::Draft then
            Error(OnlyDraftCanBeDeletedErr);
    end;

    var
        OnlyDraftCanBeDeletedErr: Label 'Only documents in Draft status can be deleted.', Comment = 'Error when trying to delete a document that is not in Draft status.';

}
