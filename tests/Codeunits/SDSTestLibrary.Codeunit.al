codeunit 50550 "SDS Test Library"
{
    procedure CreateItem(var Item: Record Item)
    begin
        Item.Init();
        Item."No." := CopyStr(DelChr(Format(CreateGuid()), '=', '{}-'), 1, 20);
        Item.Insert();
    end;

    procedure GetTestLanguageCode(): Code[10]
    var
        Language: Record Language;
    begin
        if not Language.Get('SDST') then begin
            Language.Code := 'SDST';
            Language.Name := 'SDS Test Language';
            Language.Insert();
        end;
        exit(Language.Code);
    end;

    procedure GetTestLanguageCode(LanguageCode: Code[10]): Code[10]
    var
        Language: Record Language;
    begin
        if not Language.Get(LanguageCode) then begin
            Language.Code := LanguageCode;
            Language.Name := 'SDS Test Language';
            Language.Insert();
        end;
        exit(Language.Code);
    end;

    procedure CreateDocument(ItemNo: Code[20]; LanguageCode: Code[10]; var SDSDocument: Record "SDS Document")
    begin
        SDSDocument.Init();
        SDSDocument.Validate("Item No.", ItemNo);
        SDSDocument.Validate("Language Code", LanguageCode);
        SDSDocument.Validate("Version No.", 'V1');
        SDSDocument.Insert(true);
    end;
}
