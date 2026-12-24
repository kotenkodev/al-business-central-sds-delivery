namespace MsdsDispatch.Documents;

using MsdsDispatch.Storage;
using System.Globalization;
using System.Security.AccessControl;

table 50501 "MSDS SDS Version"
{
    // Posting an invoice creates the dispatch, so a user without an MSDS permission set needs these through our code only.
    InherentPermissions = rX;
    InherentEntitlements = rX;
    Caption = 'SDS Version';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            DataClassification = SystemMetadata;
            AutoIncrement = true;
        }
        field(2; "SDS No."; Code[20])
        {
            Caption = 'SDS No.';
            TableRelation = "MSDS SDS";
            NotBlank = true;
            trigger OnValidate()
            begin
                if Status <> Status::Draft then
                    Error(OnlyDraftCanModifyKeyFieldsErr);
                AssignNextVersionNo();
            end;
        }
        field(3; "SDS Name"; Text[100])
        {
            Caption = 'SDS Name';
            FieldClass = FlowField;
            CalcFormula = lookup("MSDS SDS".Name where("No." = field("SDS No.")));
            Editable = false;
        }
        field(4; "Language Code"; Code[10])
        {
            Caption = 'Language Code';
            TableRelation = Language;
            NotBlank = true;
            trigger OnValidate()
            begin
                if Status <> Status::Draft then
                    Error(OnlyDraftCanModifyKeyFieldsErr);
                AssignNextVersionNo();
            end;
        }
        field(5; "Version No."; Code[20])
        {
            Caption = 'Version No.';
            NotBlank = true;
            trigger OnValidate()
            begin
                if Status <> Status::Draft then
                    Error(OnlyDraftCanModifyKeyFieldsErr);
            end;
        }
        field(6; "Revision Date"; Date)
        {
            Caption = 'Revision Date';

            trigger OnValidate()
            begin
                if "Revision Date" > Today() then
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
        field(8; "Status"; Enum "MSDS Document Status")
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
        field(11; "Storage Type"; Enum "MSDS Storage Type")
        {
            Caption = 'Storage Type';
            Editable = false;
        }
        field(12; "External File Path"; Text[250])
        {
            Caption = 'External File Path';
            Editable = false;
        }
        field(13; "Created By"; Code[50])
        {
            Caption = 'Created By';
            FieldClass = FlowField;
            CalcFormula = lookup(User."User Name" where("User Security ID" = field(SystemCreatedBy)));
            Editable = false;
        }
        field(14; "Activated By"; Code[50])
        {
            Caption = 'Activated By';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(15; "Activated At"; DateTime)
        {
            Caption = 'Activated At';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Entry No.") { Clustered = true; }
        key(SDSLanguageStatus; "SDS No.", "Language Code", Status) { }
        key(StatusValidUntil; Status, "Valid Until") { }
    }

    var
        RevisionDateInFutureErr: Label 'Revision Date cannot be in the future.', Comment = 'Error when the revision date is later than today';
        ValidUntilBeforeRevisionDateErr: Label 'Valid Until date cannot be before the Revision Date.', Comment = 'Error when the valid until date is earlier than the revision date.';
        OnlyDraftCanBeDeletedErr: Label 'Only documents in Draft status can be deleted.', Comment = 'Error when trying to delete a document that is not in Draft status.';
        OnlyDraftCanModifyKeyFieldsErr: Label 'SDS No., Language Code and Version No. can only be changed when Status is Draft.', Comment = 'Error when trying to change SDS No., Language Code or Version No. on a version that is not a draft.';
        DuplicateActiveVersionErr: Label 'An Active version of SDS %1 already exists in language %2.', Comment = '%1 = SDS No., %2 = Language Code';

    trigger OnInsert()
    begin
        Status := Status::Draft;
        AssignNextVersionNo();
    end;

    trigger OnModify()
    begin
        EnsureSingleActiveVersion();
    end;

    trigger OnDelete()
    var
        DocCopy: Record "MSDS SDS Version";
        Storage: Interface "MSDS File Storage";
    begin
        if Status <> Status::Draft then
            Error(OnlyDraftCanBeDeletedErr);

        DocCopy.Copy(Rec);

        if DocCopy."External File Path" <> '' then begin
            Storage := DocCopy."Storage Type";
            Storage.Remove(DocCopy);
        end;
    end;

    procedure GetStatusStyle(): Text
    begin
        case Status of
            Status::Active:
                exit(Format(PageStyle::Favorable));
            Status::Expired:
                exit(Format(PageStyle::Unfavorable));
            Status::Superseded:
                exit(Format(PageStyle::Subordinate));
            else
                exit(Format(PageStyle::Standard));
        end;
    end;

    local procedure AssignNextVersionNo()
    begin
        if (Status <> Status::Draft) or ("SDS No." = '') or ("Language Code" = '') or ("Version No." <> '') then
            exit;

        "Version No." := SuggestNextVersionNo();
    end;

    local procedure SuggestNextVersionNo(): Code[20]
    var
        OtherDoc: Record "MSDS SDS Version";
        MaxVersion: Integer;
        ParsedVersion: Integer;
    begin
        OtherDoc.SetRange("SDS No.", "SDS No.");
        OtherDoc.SetRange("Language Code", "Language Code");
        if "Entry No." <> 0 then
            OtherDoc.SetFilter("Entry No.", '<>%1', "Entry No.");
        OtherDoc.SetLoadFields("Version No.");

        MaxVersion := 0;
        if OtherDoc.FindSet() then
            repeat
                ParsedVersion := ExtractVersionNumber(OtherDoc."Version No.");
                if ParsedVersion > MaxVersion then
                    MaxVersion := ParsedVersion;
            until OtherDoc.Next() = 0;

        exit(CopyStr('V' + Format(MaxVersion + 1), 1, MaxStrLen("Version No.")));
    end;

    local procedure ExtractVersionNumber(VersionNo: Code[20]): Integer
    var
        DotPos: Integer;
        ParsedNo: Integer;
        WorkText: Text;
    begin
        WorkText := UpperCase(DelChr(VersionNo, '<>', ' '));
        if WorkText.StartsWith('V') then
            WorkText := CopyStr(WorkText, 2);

        DotPos := StrPos(WorkText, '.');
        if DotPos > 0 then
            WorkText := CopyStr(WorkText, 1, DotPos - 1);

        if Evaluate(ParsedNo, WorkText) and (ParsedNo > 0) then
            exit(ParsedNo);

        exit(0);
    end;

    local procedure EnsureSingleActiveVersion()
    var
        OtherDoc: Record "MSDS SDS Version";
    begin
        if Status <> Status::Active then
            exit;

        OtherDoc.SetRange("SDS No.", "SDS No.");
        OtherDoc.SetRange("Language Code", "Language Code");
        OtherDoc.SetRange(Status, Status::Active);
        OtherDoc.SetFilter("Entry No.", '<>%1', "Entry No.");

        if not OtherDoc.IsEmpty() then
            Error(DuplicateActiveVersionErr, "SDS No.", "Language Code");
    end;
}
