namespace MsdsDispatch.Dispatch;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using MsdsDispatch.Documents;
using MsdsDispatch.Setup;

codeunit 50521 "MSDS Dispatch Mgt"
{
    Permissions =
        tabledata "MSDS Setup" = RIM,
        tabledata "MSDS Document" = R,
        tabledata "MSDS Dispatch" = RIM,
        tabledata "MSDS Dispatch Line" = RIM;

    var
        UpdateLookbackFormulaTok: Label '<-12M>', Locked = true;
        NoRecipientEmailErr: Label 'No recipient email', Comment = 'Error text in the dispatch when the customer has no MSDS email';
        MissingMSDSErr: Label 'Missing MSDS: %1', Comment = '%1 = list of item numbers without an active MSDS';

    procedure CreateInvoiceDispatch(SalesInvHdrNo: Code[20])
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        MSDSSetup: Record "MSDS Setup";
        Customer: Record Customer;
        Dispatch: Record "MSDS Dispatch";
        ItemNos: List of [Code[20]];
        ItemNo: Code[20];
        LineNo: Integer;
        MissingItems: Text;
        ErrorText: Text;
        IsHandled: Boolean;
    begin
        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then
            exit;

        if not SalesInvoiceHeader.Get(SalesInvHdrNo) then
            exit;

        OnBeforeCreateInvoiceDispatch(SalesInvoiceHeader, IsHandled);
        if IsHandled then
            exit;

        if not Customer.Get(SalesInvoiceHeader."Sell-to Customer No.") then
            exit;
        if not Customer."MSDS Dispatch Enabled" then
            exit;

        Dispatch.SetRange("Sales Invoice No.", SalesInvHdrNo);
        if not Dispatch.IsEmpty() then
            exit;

        CollectMSDSItems(SalesInvHdrNo, ItemNos);
        if ItemNos.Count() = 0 then
            exit;

        CreateInvoiceDispatchHeader(SalesInvoiceHeader, Customer, Dispatch);

        foreach ItemNo in ItemNos do begin
            LineNo += 10000;
            if not CreateInvoiceDispatchLine(Dispatch, ItemNo, LineNo) then
                AppendToList(MissingItems, ItemNo);
        end;

        ErrorText := BuildDispatchErrorText(Dispatch."Recipient Email", MissingItems);
        if ErrorText <> '' then begin
            Dispatch.Status := Dispatch.Status::Failed;
            Dispatch."Error Text" := CopyStr(ErrorText, 1, MaxStrLen(Dispatch."Error Text"));
            Dispatch.Modify();
        end;
    end;

    procedure RetryDispatch(var Dispatch: Record "MSDS Dispatch")
    var
        Customer: Record Customer;
        DispatchLine: Record "MSDS Dispatch Line";
        MissingItems: Text;
        ErrorText: Text;
    begin
        if Dispatch.Status <> Dispatch.Status::Failed then
            exit;

        if Customer.Get(Dispatch."Customer No.") then
            Dispatch."Recipient Email" := Customer."MSDS Recipient Email";

        DispatchLine.SetRange("Dispatch Entry No.", Dispatch."Entry No.");
        if DispatchLine.FindSet(true) then
            repeat
                if not ResolveLineDocument(DispatchLine, Dispatch."Language Code") then
                    AppendToList(MissingItems, DispatchLine."Item No.");
                DispatchLine.Modify();
            until DispatchLine.Next() = 0;

        ErrorText := BuildDispatchErrorText(Dispatch."Recipient Email", MissingItems);
        if ErrorText = '' then begin
            Dispatch.Status := Dispatch.Status::Queued;
            Dispatch."Next Retry At" := 0DT;
            Dispatch."Error Text" := '';
            Dispatch."Retry Count" := 0;
        end else
            Dispatch."Error Text" := CopyStr(ErrorText, 1, MaxStrLen(Dispatch."Error Text"));

        Dispatch.Modify();
    end;

    procedure CreateUpdateDispatches(NewDocument: Record "MSDS Document")
    var
        Customer: Record Customer;
        MSDSSetup: Record "MSDS Setup";
        MSDSCustomerHistory: Codeunit "MSDS Customer History";
        CustomerNos: List of [Code[20]];
        CustNo: Code[20];
    begin
        MSDSSetup.GetSetup();
        if not MSDSSetup.Enabled then
            exit;

        MSDSCustomerHistory.FindCustomerNos(NewDocument."Item No.", CalcDate(UpdateLookbackFormulaTok, Today()), CustomerNos);
        Customer.SetLoadFields("MSDS Dispatch Enabled", "MSDS Recipient Email", "Language Code");

        foreach CustNo in CustomerNos do
            if Customer.Get(CustNo) then
                if IsUpdateRecipient(Customer, NewDocument) and (not UpdateDispatchExists(CustNo, NewDocument."Entry No.")) then
                    CreateUpdateDispatch(Customer, NewDocument);
    end;

    procedure SkipQueuedUpdatesForDocument(OldDocumentEntryNo: Integer)
    var
        Dispatch: Record "MSDS Dispatch";
    begin
        Dispatch.SetRange(Reason, Dispatch.Reason::Update);
        Dispatch.SetFilter(Status, '%1|%2', Dispatch.Status::Queued, Dispatch.Status::Failed);
        Dispatch.SetRange("Trigger Document Entry No.", OldDocumentEntryNo);
        if Dispatch.FindSet(true) then
            repeat
                Dispatch.Status := Dispatch.Status::Skipped;
                Dispatch."Next Retry At" := 0DT;
                Dispatch.Modify();
            until Dispatch.Next() = 0;
    end;

    local procedure CollectMSDSItems(SalesInvHdrNo: Code[20]; var ItemNos: List of [Code[20]])
    var
        SalesInvoiceLine: Record "Sales Invoice Line";
        Item: Record Item;
    begin
        SalesInvoiceLine.SetRange("Document No.", SalesInvHdrNo);
        SalesInvoiceLine.SetRange(Type, SalesInvoiceLine.Type::Item);
        SalesInvoiceLine.SetFilter("No.", '<>%1', '');
        SalesInvoiceLine.SetLoadFields("No.");
        Item.SetLoadFields("MSDS Required");
        if SalesInvoiceLine.FindSet() then
            repeat
                if not ItemNos.Contains(SalesInvoiceLine."No.") then
                    if Item.Get(SalesInvoiceLine."No.") and Item."MSDS Required" then
                        ItemNos.Add(Item."No.");
            until SalesInvoiceLine.Next() = 0;
    end;

    local procedure CreateInvoiceDispatchHeader(SalesInvoiceHeader: Record "Sales Invoice Header"; Customer: Record Customer; var Dispatch: Record "MSDS Dispatch")
    begin
        Dispatch.Reset();
        Dispatch.Init();
        Dispatch.Reason := Dispatch.Reason::Invoice;
        Dispatch.Status := Dispatch.Status::Queued;
        Dispatch."Sales Invoice No." := SalesInvoiceHeader."No.";
        Dispatch."Customer No." := Customer."No.";
        Dispatch."Recipient Email" := Customer."MSDS Recipient Email";
        if SalesInvoiceHeader."Language Code" <> '' then
            Dispatch."Language Code" := SalesInvoiceHeader."Language Code"
        else
            Dispatch."Language Code" := Customer."Language Code";
        Dispatch.Insert(true);
    end;

    local procedure CreateInvoiceDispatchLine(Dispatch: Record "MSDS Dispatch"; ItemNo: Code[20]; LineNo: Integer) Found: Boolean
    var
        DispatchLine: Record "MSDS Dispatch Line";
    begin
        DispatchLine.Init();
        DispatchLine."Dispatch Entry No." := Dispatch."Entry No.";
        DispatchLine."Line No." := LineNo;
        DispatchLine."Item No." := ItemNo;
        Found := ResolveLineDocument(DispatchLine, Dispatch."Language Code");
        DispatchLine.Insert(true);
    end;

    local procedure ResolveLineDocument(var DispatchLine: Record "MSDS Dispatch Line"; LanguageCode: Code[10]): Boolean
    var
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        if not MSDSDocumentMgt.FindActiveDocument(DispatchLine."Item No.", LanguageCode, MSDSDocument) then begin
            DispatchLine."MSDS Document Entry No." := 0;
            DispatchLine."Version No." := '';
            DispatchLine."File Name" := '';
            DispatchLine."Line Status" := DispatchLine."Line Status"::Missing;
            exit(false);
        end;

        SetLineDocument(DispatchLine, MSDSDocument);
        exit(true);
    end;

    local procedure SetLineDocument(var DispatchLine: Record "MSDS Dispatch Line"; MSDSDocument: Record "MSDS Document")
    begin
        DispatchLine."MSDS Document Entry No." := MSDSDocument."Entry No.";
        DispatchLine."Version No." := MSDSDocument."Version No.";
        DispatchLine."File Name" := MSDSDocument."File Name";
        DispatchLine."Line Status" := DispatchLine."Line Status"::Ready;
    end;

    local procedure IsUpdateRecipient(Customer: Record Customer; NewDocument: Record "MSDS Document"): Boolean
    var
        ResolvedDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        if (not Customer."MSDS Dispatch Enabled") or (Customer."MSDS Recipient Email" = '') then
            exit(false);

        // The customer only gets the new document if it is the one their language resolves to.
        if not MSDSDocumentMgt.FindActiveDocument(NewDocument."Item No.", Customer."Language Code", ResolvedDocument) then
            exit(false);
        exit(ResolvedDocument."Entry No." = NewDocument."Entry No.");
    end;

    local procedure UpdateDispatchExists(CustomerNo: Code[20]; DocumentEntryNo: Integer): Boolean
    var
        Dispatch: Record "MSDS Dispatch";
    begin
        Dispatch.SetRange("Customer No.", CustomerNo);
        Dispatch.SetRange(Reason, Dispatch.Reason::Update);
        Dispatch.SetRange("Trigger Document Entry No.", DocumentEntryNo);
        exit(not Dispatch.IsEmpty());
    end;

    local procedure CreateUpdateDispatch(Customer: Record Customer; NewDocument: Record "MSDS Document")
    var
        Dispatch: Record "MSDS Dispatch";
        DispatchLine: Record "MSDS Dispatch Line";
    begin
        Dispatch.Init();
        Dispatch.Reason := Dispatch.Reason::Update;
        Dispatch.Status := Dispatch.Status::Queued;
        Dispatch."Trigger Document Entry No." := NewDocument."Entry No.";
        Dispatch."Customer No." := Customer."No.";
        Dispatch."Recipient Email" := Customer."MSDS Recipient Email";
        Dispatch."Language Code" := Customer."Language Code";
        Dispatch.Insert(true);

        DispatchLine.Init();
        DispatchLine."Dispatch Entry No." := Dispatch."Entry No.";
        DispatchLine."Line No." := 10000;
        DispatchLine."Item No." := NewDocument."Item No.";
        SetLineDocument(DispatchLine, NewDocument);
        DispatchLine.Insert(true);
    end;

    local procedure BuildDispatchErrorText(RecipientEmail: Text; MissingItems: Text) ErrorText: Text
    begin
        if RecipientEmail = '' then
            ErrorText := NoRecipientEmailErr;
        if MissingItems <> '' then
            AppendToList(ErrorText, StrSubstNo(MissingMSDSErr, MissingItems), '; ');
    end;

    local procedure AppendToList(var List: Text; Value: Text)
    begin
        AppendToList(List, Value, ', ');
    end;

    local procedure AppendToList(var List: Text; Value: Text; Separator: Text)
    begin
        if List <> '' then
            List += Separator;
        List += Value;
    end;

    [IntegrationEvent(false, false)]
    local procedure OnBeforeCreateInvoiceDispatch(SalesInvoiceHeader: Record "Sales Invoice Header"; var IsHandled: Boolean)
    begin
    end;
}
