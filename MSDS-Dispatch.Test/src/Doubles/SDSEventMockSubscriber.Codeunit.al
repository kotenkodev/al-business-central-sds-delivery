namespace SdsDispatch.Test.Doubles;

using Microsoft.Sales.History;
using SdsDispatch.Dispatch;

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

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"SDS Dispatch Mgt", 'OnBeforeCreateInvoiceDispatch', '', false, false)]
    local procedure HandleOnBeforeCreateInvoiceDispatch(SalesInvoiceHeader: Record "Sales Invoice Header"; var IsHandled: Boolean)
    begin
        if BlockCreate then
            IsHandled := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"SDS Dispatch Processor", 'OnAfterDispatchSent', '', false, false)]
    local procedure HandleOnAfterDispatchSent(var Dispatch: Record "SDS Dispatch")
    begin
        SentCount += 1;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"SDS Dispatch Processor", 'OnAfterDispatchFailed', '', false, false)]
    local procedure HandleOnAfterDispatchFailed(var Dispatch: Record "SDS Dispatch"; IsPermanentFailure: Boolean)
    begin
        FailedCount += 1;
        LastPermanentFailure := IsPermanentFailure;
    end;
}
