namespace SdsDelivery.Delivery;

using Microsoft.Sales.Posting;

codeunit 50522 "SDS Sales Subscribers"
{
    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Sales-Post", 'OnAfterPostSalesDoc', '', false, false)]
    local procedure CreateDeliveryOnAfterPost(SalesInvHdrNo: Code[20]; PreviewMode: Boolean)
    begin
        HandleAfterPostSalesDoc(SalesInvHdrNo, PreviewMode);
    end;

    procedure HandleAfterPostSalesDoc(SalesInvHdrNo: Code[20]; PreviewMode: Boolean)
    var
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
    begin
        if PreviewMode then
            exit;
        if SalesInvHdrNo = '' then
            exit;

        SDSDeliveryMgt.CreateInvoiceDelivery(SalesInvHdrNo);
    end;
}
