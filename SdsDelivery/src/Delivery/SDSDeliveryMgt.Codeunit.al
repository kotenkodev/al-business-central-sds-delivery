namespace SdsDelivery.Delivery;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using SdsDelivery.Documents;
using SdsDelivery.Setup;

codeunit 50521 "SDS Delivery Mgt"
{
    Permissions =
        tabledata "SDS Setup" = RIM,
        tabledata "SDS Document" = R,
        tabledata "SDS Delivery" = RIM,
        tabledata "SDS Delivery Line" = RIM;

    var
        UpdateLookbackFormulaTok: Label '<-12M>', Locked = true;
        NoRecipientEmailErr: Label 'No recipient email', Comment = 'Error text in the delivery when the customer has no SDS email';
        MissingSDSErr: Label 'Missing SDS: %1', Comment = '%1 = list of item numbers without an active SDS';

    procedure CollectSDSItems(SalesInvHdrNo: Code[20]; var ItemNos: List of [Code[20]])
    var
        SalesInvoiceLine: Record "Sales Invoice Line";
        Item: Record Item;
    begin
        SalesInvoiceLine.SetRange("Document No.", SalesInvHdrNo);
        SalesInvoiceLine.SetRange(Type, SalesInvoiceLine.Type::Item);
        SalesInvoiceLine.SetLoadFields("No.");
        Item.SetLoadFields("SDS Required");
        if SalesInvoiceLine.FindSet() then
            repeat
                if (SalesInvoiceLine."No." <> '') and (not ItemNos.Contains(SalesInvoiceLine."No.")) then
                    if Item.Get(SalesInvoiceLine."No.") and Item."SDS Required" then
                        ItemNos.Add(Item."No.");
            until SalesInvoiceLine.Next() = 0;
    end;

    procedure RetryDelivery(var Delivery: Record "SDS Delivery")
    var
        Customer: Record Customer;
        DeliveryLine: Record "SDS Delivery Line";
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        MissingItems: Text;
        ErrorText: Text;
    begin
        if Delivery.Status <> Delivery.Status::Failed then
            exit;

        if Customer.Get(Delivery."Customer No.") then
            Delivery."Recipient Email" := Customer."SDS Recipient Email";

        DeliveryLine.SetRange("Delivery Entry No.", Delivery."Entry No.");
        if DeliveryLine.FindSet(true) then
            repeat
                if DeliveryLine."Line Status" <> DeliveryLine."Line Status"::Ready then
                    if SDSDocumentMgt.FindActiveDocument(DeliveryLine."Item No.", Delivery."Language Code", SDSDocument) then begin
                        DeliveryLine."SDS Document Entry No." := SDSDocument."Entry No.";
                        DeliveryLine."Version No." := SDSDocument."Version No.";
                        DeliveryLine."File Name" := SDSDocument."File Name";
                        DeliveryLine."Line Status" := DeliveryLine."Line Status"::Ready;
                        DeliveryLine.Modify();
                    end else begin
                        if MissingItems <> '' then
                            MissingItems += ', ';
                        MissingItems += DeliveryLine."Item No.";
                    end;
            until DeliveryLine.Next() = 0;

        ErrorText := BuildDeliveryErrorText(Delivery."Recipient Email", MissingItems);
        if ErrorText = '' then begin
            Delivery.Status := Delivery.Status::Queued;
            Delivery."Next Retry At" := 0DT;
            Delivery."Error Text" := '';
            Delivery."Retry Count" := 0;
        end else
            Delivery."Error Text" := CopyStr(ErrorText, 1, MaxStrLen(Delivery."Error Text"));

        Delivery.Modify();
    end;

    procedure CreateInvoiceDelivery(SalesInvHdrNo: Code[20])
    var
        SalesInvoiceHeader: Record "Sales Invoice Header";
        SDSSetup: Record "SDS Setup";
        Customer: Record Customer;
        Delivery: Record "SDS Delivery";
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

        OnBeforeCreateInvoiceDelivery(SalesInvoiceHeader, IsHandled);
        if IsHandled then
            exit;

        if not Customer.Get(SalesInvoiceHeader."Sell-to Customer No.") then
            exit;

        if not Customer."SDS Delivery Enabled" then
            exit;

        Delivery.SetRange("Sales Invoice No.", SalesInvHdrNo);
        if not Delivery.IsEmpty() then
            exit;

        CollectSDSItems(SalesInvHdrNo, ItemNos);
        if ItemNos.Count() = 0 then
            exit;

        CreateDeliveryHeader(SalesInvoiceHeader, SalesInvHdrNo, Customer, Delivery);

        foreach ItemNo in ItemNos do begin
            LineNo += 10000;
            if not CreateDeliveryLine(Delivery, ItemNo, LineNo) then begin
                if MissingItems <> '' then
                    MissingItems += ', ';
                MissingItems += ItemNo;
            end;
        end;

        ErrorText := BuildDeliveryErrorText(Delivery."Recipient Email", MissingItems);

        if ErrorText <> '' then begin
            Delivery.Status := Delivery.Status::Failed;
            Delivery."Error Text" := CopyStr(ErrorText, 1, MaxStrLen(Delivery."Error Text"));
            Delivery.Modify();
        end;
    end;

    local procedure BuildDeliveryErrorText(RecipientEmail: Text; MissingItems: Text): Text
    var
        ErrorText: Text;
    begin
        if RecipientEmail = '' then
            ErrorText := NoRecipientEmailErr;

        if MissingItems <> '' then begin
            if ErrorText <> '' then
                ErrorText += '; ';
            ErrorText += StrSubstNo(MissingSDSErr, MissingItems);
        end;

        exit(ErrorText);
    end;

    local procedure CreateDeliveryHeader(SalesInvoiceHeader: Record "Sales Invoice Header"; SalesInvHdrNo: Code[20]; Customer: Record Customer; var Delivery: Record "SDS Delivery")
    begin
        Delivery.Reset();
        Delivery.Init();
        Delivery.Reason := Delivery.Reason::Invoice;
        Delivery.Status := Delivery.Status::Queued;
        Delivery."Sales Invoice No." := SalesInvHdrNo;
        Delivery."Customer No." := Customer."No.";

        if SalesInvoiceHeader."Language Code" <> '' then
            Delivery."Language Code" := SalesInvoiceHeader."Language Code"
        else
            Delivery."Language Code" := Customer."Language Code";
        Delivery."Recipient Email" := Customer."SDS Recipient Email";

        Delivery.Insert(true);
    end;

    local procedure CreateDeliveryLine(Delivery: Record "SDS Delivery"; ItemNo: Code[20]; LineNo: Integer): Boolean
    var
        DeliveryLine: Record "SDS Delivery Line";
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        Found: Boolean;
    begin
        DeliveryLine.Init();
        DeliveryLine."Delivery Entry No." := Delivery."Entry No.";
        DeliveryLine."Line No." := LineNo;
        DeliveryLine."Item No." := ItemNo;

        Found := SDSDocumentMgt.FindActiveDocument(ItemNo, Delivery."Language Code", SDSDocument);

        if Found then begin
            DeliveryLine."SDS Document Entry No." := SDSDocument."Entry No.";
            DeliveryLine."Version No." := SDSDocument."Version No.";
            DeliveryLine."File Name" := SDSDocument."File Name";
            DeliveryLine."Line Status" := DeliveryLine."Line Status"::Ready;
        end else
            DeliveryLine."Line Status" := DeliveryLine."Line Status"::Missing;
        DeliveryLine.Insert(true);
        exit(Found);
    end;

    procedure SkipQueuedUpdatesForDocument(OldDocumentEntryNo: Integer)
    var
        Delivery: Record "SDS Delivery";
    begin
        Delivery.SetRange(Reason, Delivery.Reason::Update);
        Delivery.SetRange(Status, Delivery.Status::Queued);
        Delivery.SetRange("Trigger Document Entry No.", OldDocumentEntryNo);
        if Delivery.FindSet(true) then
            repeat
                Delivery.Status := Delivery.Status::Skipped;
                Delivery."Next Retry At" := 0DT;
                Delivery.Modify();
            until Delivery.Next() = 0;
    end;

    procedure CreateUpdateDeliveries(NewDocument: Record "SDS Document")
    var
        Customer: Record Customer;
        Delivery: Record "SDS Delivery";
        DeliveryLine: Record "SDS Delivery Line";
        ResolvedDoc: Record "SDS Document";
        SDSSetup: Record "SDS Setup";
        SDSCustomerHistory: Codeunit "SDS Customer History";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        CustomerNos: List of [Code[20]];
        CustNo: Code[20];
        FromDate: Date;
    begin
        SDSSetup.GetSetup();
        if not SDSSetup.Enabled then
            exit;

        FromDate := CalcDate(UpdateLookbackFormulaTok, Today());
        SDSCustomerHistory.FindCustomerNos(NewDocument."Item No.", FromDate, CustomerNos);
        Customer.SetLoadFields("SDS Delivery Enabled", "SDS Recipient Email", "Language Code");

        foreach CustNo in CustomerNos do
            if Customer.Get(CustNo) and Customer."SDS Delivery Enabled" and (Customer."SDS Recipient Email" <> '') then
                if SDSDocumentMgt.FindActiveDocument(NewDocument."Item No.", Customer."Language Code", ResolvedDoc) and
                   (ResolvedDoc."Entry No." = NewDocument."Entry No.")
                then begin
                    Delivery.Reset();
                    Delivery.SetRange("Customer No.", CustNo);
                    Delivery.SetRange(Reason, Delivery.Reason::Update);
                    Delivery.SetRange("Trigger Document Entry No.", NewDocument."Entry No.");
                    if Delivery.IsEmpty() then begin
                        Clear(Delivery);
                        Delivery.Init();
                        Delivery.Reason := Delivery.Reason::Update;
                        Delivery."Trigger Document Entry No." := NewDocument."Entry No.";
                        Delivery."Customer No." := CustNo;
                        Delivery."Recipient Email" := Customer."SDS Recipient Email";
                        Delivery."Language Code" := Customer."Language Code";
                        Delivery.Status := Delivery.Status::Queued;
                        Delivery.Insert(true);

                        Clear(DeliveryLine);
                        DeliveryLine.Init();
                        DeliveryLine."Delivery Entry No." := Delivery."Entry No.";
                        DeliveryLine."Line No." := 10000;
                        DeliveryLine."Item No." := NewDocument."Item No.";
                        DeliveryLine."SDS Document Entry No." := NewDocument."Entry No.";
                        DeliveryLine."Version No." := NewDocument."Version No.";
                        DeliveryLine."File Name" := NewDocument."File Name";
                        DeliveryLine."Line Status" := DeliveryLine."Line Status"::Ready;
                        DeliveryLine.Insert(true);
                    end;
                end;
    end;

    [IntegrationEvent(false, false)]
    local procedure OnBeforeCreateInvoiceDelivery(SalesInvoiceHeader: Record "Sales Invoice Header"; var IsHandled: Boolean)
    begin
    end;
}
