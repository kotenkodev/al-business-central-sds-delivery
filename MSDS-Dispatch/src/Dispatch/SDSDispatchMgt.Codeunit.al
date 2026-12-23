namespace SdsDispatch.Dispatch;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using SdsDispatch.Documents;
using SdsDispatch.Setup;

codeunit 50521 "SDS Dispatch Mgt"
{
    Permissions =
        tabledata "SDS Setup" = RIM,
        tabledata "SDS Document" = R,
        tabledata "SDS Dispatch" = RIM,
        tabledata "SDS Dispatch Line" = RIM;

    var
        UpdateLookbackFormulaTok: Label '<-12M>', Locked = true;
        NoRecipientEmailErr: Label 'No recipient email', Comment = 'Error text in the dispatch when the customer has no SDS email';
        MissingSDSErr: Label 'Missing SDS: %1', Comment = '%1 = list of item numbers without an active SDS';

    procedure CreateInvoiceDispatch(SalesInvHdrNo: Code[20])
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SDSSetup: Record "SDS Setup";
        Customer: Record Customer;
        Dispatch: Record "SDS Dispatch";
        ItemNos: List of [Code[20]];
        ItemNo: Code[20];
        LineNo: Integer;
        MissingItems: Text;
        ErrorText: Text;
        IsHandled: Boolean;
    begin
        SDSSetup.GetSetup();
        if not SDSSetup.Enabled then
            exit;

        if not SalesInvoiceHeader.Get(SalesInvHdrNo) then
            exit;

        OnBeforeCreateInvoiceDispatch(SalesInvoiceHeader, IsHandled);
        if IsHandled then
            exit;

        if not Customer.Get(SalesInvoiceHeader."Sell-to Customer No.") then
            exit;
        if not Customer."SDS Dispatch Enabled" then
            exit;

        Dispatch.SetRange("Sales Invoice No.", SalesInvHdrNo);
        if not Dispatch.IsEmpty() then
            exit;

        CollectSDSItems(SalesInvHdrNo, ItemNos);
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

    procedure RetryDispatch(var Dispatch: Record "SDS Dispatch")
    var
        Customer: Record Customer;
        DispatchLine: Record "SDS Dispatch Line";
        MissingItems: Text;
        ErrorText: Text;
    begin
        if Dispatch.Status <> Dispatch.Status::Failed then
            exit;

        if Customer.Get(Dispatch."Customer No.") then
            Dispatch."Recipient Email" := Customer."SDS Recipient Email";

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

    procedure CreateUpdateDispatches(NewDocument: Record "SDS Document")
    var
        Customer: Record Customer;
        SDSSetup: Record "SDS Setup";
        SDSCustomerHistory: Codeunit "SDS Customer History";
        CustomerNos: List of [Code[20]];
        CustNo: Code[20];
    begin
        SDSSetup.GetSetup();
        if not SDSSetup.Enabled then
            exit;

        SDSCustomerHistory.FindCustomerNos(NewDocument."Item No.", CalcDate(UpdateLookbackFormulaTok, Today()), CustomerNos);
        Customer.SetLoadFields("SDS Dispatch Enabled", "SDS Recipient Email", "Language Code");

        foreach CustNo in CustomerNos do
            if Customer.Get(CustNo) then
                if IsUpdateRecipient(Customer, NewDocument) and (not UpdateDispatchExists(CustNo, NewDocument."Entry No.")) then
                    CreateUpdateDispatch(Customer, NewDocument);
    end;

    procedure SkipQueuedUpdatesForDocument(OldDocumentEntryNo: Integer)
    var
        Dispatch: Record "SDS Dispatch";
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

    local procedure CollectSDSItems(SalesInvHdrNo: Code[20]; var ItemNos: List of [Code[20]])
    var
        SalesInvoiceLine: Record "Sales Invoice Line";
        Item: Record Item;
    begin
        SalesInvoiceLine.SetRange("Document No.", SalesInvHdrNo);
        SalesInvoiceLine.SetRange(Type, SalesInvoiceLine.Type::Item);
        SalesInvoiceLine.SetFilter("No.", '<>%1', '');
        SalesInvoiceLine.SetLoadFields("No.");
        Item.SetLoadFields("SDS Required");
        if SalesInvoiceLine.FindSet() then
            repeat
                if not ItemNos.Contains(SalesInvoiceLine."No.") then
                    if Item.Get(SalesInvoiceLine."No.") and Item."SDS Required" then
                        ItemNos.Add(Item."No.");
            until SalesInvoiceLine.Next() = 0;
    end;

    local procedure CreateInvoiceDispatchHeader(SalesInvoiceHeader: Record "Sales Invoice Header"; Customer: Record Customer; var Dispatch: Record "SDS Dispatch")
    begin
        Dispatch.Reset();
        Dispatch.Init();
        Dispatch.Reason := Dispatch.Reason::Invoice;
        Dispatch.Status := Dispatch.Status::Queued;
        Dispatch."Sales Invoice No." := SalesInvoiceHeader."No.";
        Dispatch."Customer No." := Customer."No.";
        Dispatch."Recipient Email" := Customer."SDS Recipient Email";
        if SalesInvoiceHeader."Language Code" <> '' then
            Dispatch."Language Code" := SalesInvoiceHeader."Language Code"
        else
            Dispatch."Language Code" := Customer."Language Code";
        Dispatch.Insert(true);
    end;

    local procedure CreateInvoiceDispatchLine(Dispatch: Record "SDS Dispatch"; ItemNo: Code[20]; LineNo: Integer) Found: Boolean
    var
        DispatchLine: Record "SDS Dispatch Line";
    begin
        DispatchLine.Init();
        DispatchLine."Dispatch Entry No." := Dispatch."Entry No.";
        DispatchLine."Line No." := LineNo;
        DispatchLine."Item No." := ItemNo;
        Found := ResolveLineDocument(DispatchLine, Dispatch."Language Code");
        DispatchLine.Insert(true);
    end;

    local procedure ResolveLineDocument(var DispatchLine: Record "SDS Dispatch Line"; LanguageCode: Code[10]): Boolean
    var
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
    begin
        if not SDSDocumentMgt.FindActiveDocument(DispatchLine."Item No.", LanguageCode, SDSDocument) then begin
            DispatchLine."SDS Document Entry No." := 0;
            DispatchLine."Version No." := '';
            DispatchLine."File Name" := '';
            DispatchLine."Line Status" := DispatchLine."Line Status"::Missing;
            exit(false);
        end;

        SetLineDocument(DispatchLine, SDSDocument);
        exit(true);
    end;

    local procedure SetLineDocument(var DispatchLine: Record "SDS Dispatch Line"; SDSDocument: Record "SDS Document")
    begin
        DispatchLine."SDS Document Entry No." := SDSDocument."Entry No.";
        DispatchLine."Version No." := SDSDocument."Version No.";
        DispatchLine."File Name" := SDSDocument."File Name";
        DispatchLine."Line Status" := DispatchLine."Line Status"::Ready;
    end;

    local procedure IsUpdateRecipient(Customer: Record Customer; NewDocument: Record "SDS Document"): Boolean
    var
        ResolvedDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
    begin
        if (not Customer."SDS Dispatch Enabled") or (Customer."SDS Recipient Email" = '') then
            exit(false);

        // The customer only gets the new document if it is the one their language resolves to.
        if not SDSDocumentMgt.FindActiveDocument(NewDocument."Item No.", Customer."Language Code", ResolvedDocument) then
            exit(false);
        exit(ResolvedDocument."Entry No." = NewDocument."Entry No.");
    end;

    local procedure UpdateDispatchExists(CustomerNo: Code[20]; DocumentEntryNo: Integer): Boolean
    var
        Dispatch: Record "SDS Dispatch";
    begin
        Dispatch.SetRange("Customer No.", CustomerNo);
        Dispatch.SetRange(Reason, Dispatch.Reason::Update);
        Dispatch.SetRange("Trigger Document Entry No.", DocumentEntryNo);
        exit(not Dispatch.IsEmpty());
    end;

    local procedure CreateUpdateDispatch(Customer: Record Customer; NewDocument: Record "SDS Document")
    var
        Dispatch: Record "SDS Dispatch";
        DispatchLine: Record "SDS Dispatch Line";
    begin
        Dispatch.Init();
        Dispatch.Reason := Dispatch.Reason::Update;
        Dispatch.Status := Dispatch.Status::Queued;
        Dispatch."Trigger Document Entry No." := NewDocument."Entry No.";
        Dispatch."Customer No." := Customer."No.";
        Dispatch."Recipient Email" := Customer."SDS Recipient Email";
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
            AppendToList(ErrorText, StrSubstNo(MissingSDSErr, MissingItems), '; ');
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
