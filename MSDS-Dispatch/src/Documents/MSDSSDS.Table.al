namespace MsdsDispatch.Documents;

/// <summary>
/// One Safety Data Sheet. Its files are "MSDS SDS Version" records, the items it covers are "MSDS Item SDS" records.
/// </summary>
table 50517 "MSDS SDS"
{
    Caption = 'Safety Data Sheet';
    DataClassification = CustomerContent;
    LookupPageId = "MSDS SDS List";
    DrillDownPageId = "MSDS SDS List";

    fields
    {
        field(1; "No."; Code[20])
        {
            Caption = 'No.';
        }
        field(2; Name; Text[100])
        {
            Caption = 'Name';
        }
        field(3; "Item Count"; Integer)
        {
            Caption = 'Items';
            FieldClass = FlowField;
            CalcFormula = count("MSDS Item SDS" where("SDS No." = field("No.")));
            Editable = false;
        }
        field(4; "Active Versions"; Integer)
        {
            Caption = 'Active Versions';
            FieldClass = FlowField;
            CalcFormula = count("MSDS SDS Version" where("SDS No." = field("No."), Status = const(Active)));
            Editable = false;
        }
        field(5; "Draft Versions"; Integer)
        {
            Caption = 'Drafts';
            FieldClass = FlowField;
            CalcFormula = count("MSDS SDS Version" where("SDS No." = field("No."), Status = const(Draft)));
            Editable = false;
        }
        field(6; "Expired Versions"; Integer)
        {
            Caption = 'Expired Versions';
            FieldClass = FlowField;
            CalcFormula = count("MSDS SDS Version" where("SDS No." = field("No."), Status = const(Expired)));
            Editable = false;
        }
    }

    keys
    {
        key(PK; "No.") { Clustered = true; }
    }

    fieldgroups
    {
        fieldgroup(DropDown; "No.", Name) { }
    }

    var
        FirstNoTok: Label 'SDS-0001', Locked = true;
        AutomaticNoFilterTok: Label 'SDS-????', Locked = true;
        HasSentVersionsErr: Label 'You cannot delete SDS %1 because it has versions that were activated. They are the record of what customers received.', Comment = '%1 = SDS No.';

    trigger OnInsert()
    begin
        if "No." = '' then
            "No." := FindNextNo();
    end;

    trigger OnDelete()
    var
        ItemSDS: Record "MSDS Item SDS";
        SDSVersion: Record "MSDS SDS Version";
    begin
        SDSVersion.SetRange("SDS No.", "No.");
        SDSVersion.SetFilter(Status, '<>%1', SDSVersion.Status::Draft);
        if not SDSVersion.IsEmpty() then
            Error(HasSentVersionsErr, "No.");

        SDSVersion.SetRange(Status);
        SDSVersion.DeleteAll(true);
        ItemSDS.SetRange("SDS No.", "No.");
        ItemSDS.DeleteAll(true);
    end;

    /// <summary>
    /// Returns the languages that have an active version, for example "ENU, LTH".
    /// </summary>
    procedure GetActiveLanguages() Languages: Text
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        SDSVersion.SetCurrentKey("SDS No.", "Language Code", Status);
        SDSVersion.SetRange("SDS No.", "No.");
        SDSVersion.SetRange(Status, SDSVersion.Status::Active);
        SDSVersion.SetLoadFields("Language Code");
        if SDSVersion.FindSet() then
            repeat
                if Languages <> '' then
                    Languages += ', ';
                Languages += SDSVersion."Language Code";
            until SDSVersion.Next() = 0;
    end;

    local procedure FindNextNo() NextNo: Code[20]
    var
        SDS: Record "MSDS SDS";
    begin
        SDS.SetLoadFields("No.");
        SDS.SetFilter("No.", AutomaticNoFilterTok);
        if not SDS.FindLast() then
            exit(FirstNoTok);

        NextNo := IncStr(SDS."No.");
        SDS.Reset();
        while (NextNo <> '') and SDS.Get(NextNo) do
            NextNo := IncStr(NextNo);
        if NextNo = '' then
            NextNo := FirstNoTok;
    end;
}
