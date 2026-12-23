namespace MsdsDispatch.Documents;

using Microsoft.Sales.History;

codeunit 50529 "MSDS Customer History"
{
    procedure FindInvoiceNos(ItemNo: Code[20]; FromDate: Date; var InvoiceNos: List of [Code[20]])
    var
        SalesInvoiceLine: Record "Sales Invoice Line";
    begin
        SalesInvoiceLine.SetRange(Type, SalesInvoiceLine.Type::Item);
        SalesInvoiceLine.SetRange("No.", ItemNo);
        SalesInvoiceLine.SetFilter("Posting Date", '>=%1', FromDate);
        SalesInvoiceLine.SetLoadFields("Document No.");
        if SalesInvoiceLine.FindSet() then
            repeat
                if not InvoiceNos.Contains(SalesInvoiceLine."Document No.") then
                    InvoiceNos.Add(SalesInvoiceLine."Document No.");
            until SalesInvoiceLine.Next() = 0;
    end;
}
