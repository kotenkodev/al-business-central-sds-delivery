namespace SdsDispatch.Dispatch;

using Microsoft.Sales.Posting;

codeunit 50522 "SDS Sales Subscribers"
{
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Sales-Post", 'OnAfterPostSalesDoc', '', false, false)]
    local procedure CreateDispatchOnAfterPost(SalesInvHdrNo: Code[20]; PreviewMode: Boolean)
    begin
        HandleAfterPostSalesDoc(SalesInvHdrNo, PreviewMode);
    end;

    procedure HandleAfterPostSalesDoc(SalesInvHdrNo: Code[20]; PreviewMode: Boolean)
    var
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
    begin
        if PreviewMode then
            exit;
        if SalesInvHdrNo = '' then
            exit;

        SDSDispatchMgt.CreateInvoiceDispatch(SalesInvHdrNo);
    end;
}
