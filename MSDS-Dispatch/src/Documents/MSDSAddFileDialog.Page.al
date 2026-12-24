namespace MsdsDispatch.Documents;

using Microsoft.Foundation.Address;
using System.Globalization;
using System.Utilities;

/// <summary>
/// Adds a PDF as a new version of an SDS. For an item it also creates the SDS and links it. OK saves the data, so an
/// error keeps the dialog open with everything that the user entered.
/// </summary>
page 50521 "MSDS Add File Dialog"
{
    Caption = 'Add File';
    PageType = StandardDialog;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            group(NewSheet)
            {
                Caption = 'New Safety Data Sheet';
                Visible = ItemNo <> '';

                field(NameField; SDSName)
                {
                    Caption = 'Name';
                    ShowMandatory = true;
                    ToolTip = 'Specifies the name of the new Safety Data Sheet. It is filled in from the item.';
                }
            }
            group(FileGroup)
            {
                Caption = 'File';

                field(FileNameField; FileNameText)
                {
                    Caption = 'PDF File';
                    Editable = false;
                    ShowMandatory = true;
                    ToolTip = 'Specifies the PDF of the Safety Data Sheet. Choose the text to select a file.';

                    trigger OnDrillDown()
                    begin
                        ChooseFile();
                    end;
                }
                field(LanguageCodeField; SDSVersion."Language Code")
                {
                    Caption = 'Language Code';
                    ShowMandatory = true;
                    TableRelation = Language;
                    ToolTip = 'Specifies the language of the PDF. The lookup shows the languages of the countries that you deliver to.';

                    trigger OnValidate()
                    begin
                        SuggestVersionNo();
                    end;

                    trigger OnLookup(var Text: Text): Boolean
                    begin
                        exit(LookupLanguage(Text));
                    end;
                }
                field(RevisionDateField; SDSVersion."Revision Date")
                {
                    Caption = 'Revision Date';
                    ShowMandatory = true;
                    ToolTip = 'Specifies the revision date that is printed in the PDF.';

                    trigger OnValidate()
                    begin
                        SDSVersion.Validate("Revision Date");
                    end;
                }
                field(VersionNoField; SDSVersion."Version No.")
                {
                    Caption = 'Version No.';
                    Visible = ItemNo = '';
                    ToolTip = 'Specifies the version. It is filled in when you choose the language, and you can change it to the version that is printed in the PDF.';
                }
                field(ActivateField; ActivateVersion)
                {
                    Caption = 'Activate';
                    ToolTip = 'Specifies whether the version becomes active at once. If customers must get it, you are asked first. Turn it off to save a draft.';
                }
            }
        }
    }

    var
        SDSVersion: Record "MSDS SDS Version";
        TempBlob: Codeunit "Temp Blob";
        ItemNo: Code[20];
        SDSNo: Code[20];
        SDSName: Text[100];
        FileName: Text;
        FileNameText: Text;
        ActivateVersion: Boolean;
        ChooseFileLbl: Label 'Choose a PDF file', Comment = 'Text of the link that opens the file selection';
        NoFileErr: Label 'Choose a PDF file.', Comment = 'Error when the user closes the dialog with OK without a file';
        NoLanguageErr: Label 'Choose the language of the PDF.', Comment = 'Error when the user closes the dialog with OK without a language';
        NoRevisionDateErr: Label 'Enter the revision date that is printed in the PDF.', Comment = 'Error when the user closes the dialog with OK without a revision date';
        NoNameErr: Label 'Enter the name of the Safety Data Sheet.', Comment = 'Error when a new SDS has no name';

    trigger OnInit()
    begin
        ActivateVersion := true;
        FileNameText := ChooseFileLbl;
    end;

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    begin
        if CloseAction = Action::OK then
            SaveVersion();
        exit(true);
    end;

    /// <summary>
    /// The file becomes a version of this SDS. The language can be empty.
    /// </summary>
    procedure SetSDS(NewSDSNo: Code[20]; LanguageCode: Code[10])
    begin
        SDSNo := NewSDSNo;
        SDSVersion."Language Code" := LanguageCode;
        SuggestVersionNo();
    end;

    /// <summary>
    /// The file becomes the first version of a new SDS of this item.
    /// </summary>
    procedure SetNewSDSForItem(NewItemNo: Code[20]; NewName: Text[100])
    begin
        ItemNo := NewItemNo;
        SDSName := NewName;
    end;

    procedure SetFile(NewFileName: Text; var InStr: InStream)
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        NewTempBlob: Codeunit "Temp Blob";
    begin
        // A file that is refused must not replace the file that was chosen before.
        MSDSDocumentMgt.ReadPdf(NewFileName, InStr, NewTempBlob);
        TempBlob := NewTempBlob;
        FileName := NewFileName;
        FileNameText := NewFileName;
    end;

    procedure GetSavedVersion(var SavedVersion: Record "MSDS SDS Version")
    begin
        SavedVersion.Get(SDSVersion."Entry No.");
    end;

    procedure IsActivationRequested(): Boolean
    begin
        exit(ActivateVersion);
    end;

    local procedure ChooseFile()
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        InStr: InStream;
        NewFileName: Text;
    begin
        if MSDSDocumentMgt.SelectPdf(NewFileName, InStr) then
            SetFile(NewFileName, InStr);
    end;

    local procedure SuggestVersionNo()
    begin
        SDSVersion."SDS No." := SDSNo;
        SDSVersion."Version No." := '';
        SDSVersion.Validate("Language Code");
    end;

    local procedure LookupLanguage(var Text: Text): Boolean
    var
        CountryRegion: Record "Country/Region";
        Language: Record Language;
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LanguageCodes: List of [Code[20]];
    begin
        CountryRegion.SetFilter("MSDS Language Code", '<>%1', '');
        CountryRegion.SetLoadFields("MSDS Language Code");
        if CountryRegion.FindSet() then
            repeat
                if not LanguageCodes.Contains(CountryRegion."MSDS Language Code") then
                    LanguageCodes.Add(CountryRegion."MSDS Language Code");
            until CountryRegion.Next() = 0;
        if LanguageCodes.Count() > 0 then
            Language.SetFilter(Code, MSDSDocumentMgt.BuildFilter(LanguageCodes));
        if Page.RunModal(0, Language) <> Action::LookupOK then
            exit(false);
        Text := Language.Code;
        exit(true);
    end;

    local procedure SaveVersion()
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        InStr: InStream;
        NewSDSNo: Code[20];
    begin
        if (ItemNo <> '') and (SDSName = '') then
            Error(NoNameErr);
        if not TempBlob.HasValue() then
            Error(NoFileErr);
        if SDSVersion."Language Code" = '' then
            Error(NoLanguageErr);
        if SDSVersion."Revision Date" = 0D then
            Error(NoRevisionDateErr);

        NewSDSNo := SDSNo;
        if ItemNo <> '' then
            NewSDSNo := MSDSDocumentMgt.CreateSDSForItem(ItemNo, SDSName);
        TempBlob.CreateInStream(InStr);
        MSDSDocumentMgt.CreateVersion(NewSDSNo, SDSVersion, FileName, InStr);
    end;
}
