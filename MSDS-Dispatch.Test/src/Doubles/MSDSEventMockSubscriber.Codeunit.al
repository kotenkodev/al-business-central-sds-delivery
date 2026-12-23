namespace MsdsDispatch.Test.Doubles;

using Microsoft.Sales.History;
using MsdsDispatch.Dispatch;

codeunit 50560 "MSDS Event Mock Subscriber"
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

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"MSDS Dispatch Mgt", 'OnBeforeCreateInvoiceDispatch', '', false, false)]
    local procedure HandleOnBeforeCreateInvoiceDispatch(SalesInvoiceHeader: Record "Sales Invoice Header"; var IsHandled: Boolean)
    begin
        if BlockCreate then
            IsHandled := true;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"MSDS Dispatch Processor", 'OnAfterDispatchSent', '', false, false)]
    local procedure HandleOnAfterDispatchSent(var Dispatch: Record "MSDS Dispatch")
    begin
        SentCount += 1;
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"MSDS Dispatch Processor", 'OnAfterDispatchFailed', '', false, false)]
    local procedure HandleOnAfterDispatchFailed(var Dispatch: Record "MSDS Dispatch"; IsPermanentFailure: Boolean)
    begin
        FailedCount += 1;
        LastPermanentFailure := IsPermanentFailure;
    end;
}
