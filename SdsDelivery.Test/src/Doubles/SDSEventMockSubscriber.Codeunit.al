namespace SdsDelivery.Test.Doubles;

using Microsoft.Sales.History;
using SdsDelivery.Delivery;

codeunit 50560 "SDS Event Mock Subscriber"
{
    EventSubscriberInstance = Manual;

    var
        BlockCreate: Boolean;
        SentCount: Integer;
        FailedCount: Integer;
        LastPermanentFailure: Boolean;

    procedure SetBlockCreate(Value: Boolean)
    begin
        BlockCreate := Value;
    end;

    procedure GetSentCount(): Integer
    begin
        exit(SentCount);
    end;

    procedure GetFailedCount(): Integer
    begin
        exit(FailedCount);
    end;

    procedure GetLastPermanentFailure(): Boolean
    begin
        exit(LastPermanentFailure);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"SDS Delivery Mgt", 'OnBeforeCreateInvoiceDelivery', '', false, false)]
    local procedure HandleOnBeforeCreateInvoiceDelivery(SalesInvoiceHeader: Record "Sales Invoice Header"; var IsHandled: Boolean)
    begin
        if BlockCreate then
            IsHandled := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"SDS Delivery Processor", 'OnAfterDeliverySent', '', false, false)]
    local procedure HandleOnAfterDeliverySent(var Delivery: Record "SDS Delivery")
    begin
        SentCount += 1;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"SDS Delivery Processor", 'OnAfterDeliveryFailed', '', false, false)]
    local procedure HandleOnAfterDeliveryFailed(var Delivery: Record "SDS Delivery"; IsPermanentFailure: Boolean)
    begin
        FailedCount += 1;
        LastPermanentFailure := IsPermanentFailure;
    end;
}
