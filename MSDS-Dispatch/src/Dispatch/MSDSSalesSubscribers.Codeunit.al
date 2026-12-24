namespace MsdsDispatch.Dispatch;

using Microsoft.Sales.Posting;

codeunit 50522 "MSDS Sales Subscribers"
{
    InherentPermissions = X;
    InherentEntitlements = X;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Sales-Post", 'OnAfterPostSalesDoc', '', false, false)]
    local procedure CreateDispatchOnAfterPost(SalesInvHdrNo: Code[20]; PreviewMode: Boolean)
    begin
        HandleAfterPostSalesDoc(SalesInvHdrNo, PreviewMode);
    end;

    procedure HandleAfterPostSalesDoc(SalesInvHdrNo: Code[20]; PreviewMode: Boolean)
    var
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
    begin
        if PreviewMode then
            exit;
        if SalesInvHdrNo = '' then
            exit;

        MSDSDispatchMgt.CreateInvoiceDispatch(SalesInvHdrNo);
    end;
}
