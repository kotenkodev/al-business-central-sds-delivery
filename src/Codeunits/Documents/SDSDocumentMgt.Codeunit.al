codeunit 50520 "SDS Document Mgt"
{

    var
        CannotActivateExpiredErr: Label 'Cannot activate an expired SDS document.', Comment = 'Error when trying to activate an SDS document whose Valid Until date is in the past.';

    procedure Activate(var SDSDocument: Record "SDS Document")
    var
        OtherDoc: Record "SDS Document";
    begin
        if IsExpired(SDSDocument) then
            Error(CannotActivateExpiredErr);

        OtherDoc.SetRange("Item No.", SDSDocument."Item No.");
        OtherDoc.SetRange("Language Code", SDSDocument."Language Code");
        OtherDoc.SetRange("Status", OtherDoc.Status::Active);
        OtherDoc.SetFilter("Entry No.", '<>%1', SDSDocument."Entry No.");

        OtherDoc.ModifyAll(Status, OtherDoc.Status::Superseded);

        SDSDocument.Status := SDSDocument.Status::Active;
        SDSDocument.Modify();
    end;

    procedure IsExpired(SDSDocument: Record "SDS Document"): Boolean
    begin
        exit((SDSDocument."Valid Until" <> 0D) and (SDSDocument."Valid Until" < Today()));
    end;

    procedure IsExpiringSoon(SDSDocument: Record "SDS Document"): Boolean
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
        exit((SDSDocument."Valid Until" <> 0D) and (not IsExpired(SDSDocument)) and (SDSDocument."Valid Until" <= Today() + SDSSetup."Warning Days"));
    end;

    procedure FindActiveDocument(ItemNo: Code[20]; LanguageCode: Code[10]; var SDSDocument: Record "SDS Document"): Boolean
    var
        SDSSetup: Record "SDS Setup";
    begin
        if FindByLanguage(ItemNo, LanguageCode, SDSDocument) then
            exit(true)
        else begin
            SDSSetup.GetSetup();
            if (SDSSetup."Default Language Code" <> '') and (SDSSetup."Default Language Code" <> LanguageCode) then
                exit(FindByLanguage(ItemNo, SDSSetup."Default Language Code", SDSDocument));
        end;
    end;

    local procedure FindByLanguage(ItemNo: Code[20]; LanguageCode: Code[10]; var SDSDocument: Record "SDS Document"): Boolean
    begin
        SDSDocument.Reset();
        SDSDocument.SetRange("Item No.", ItemNo);
        SDSDocument.SetRange("Language Code", LanguageCode);
        SDSDocument.SetRange(Status, SDSDocument.Status::Active);
        if SDSDocument.FindFirst() then
            exit(not IsExpired(SDSDocument));
        exit(false);
    end;

}
