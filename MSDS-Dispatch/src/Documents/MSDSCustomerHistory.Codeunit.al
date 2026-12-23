namespace MsdsDispatch.Documents;

using Microsoft.Sales.History;

codeunit 50529 "MSDS Customer History"
{
    procedure FindCustomerNos(ItemNo: Code[20]; FromDate: Date; var CustomerNos: List of [Code[20]])
    var
        SalesInvoiceLine: Record "Sales Invoice Line";
        CustNo: Code[20];
    begin
        SalesInvoiceLine.SetRange(Type, SalesInvoiceLine.Type::Item);
        SalesInvoiceLine.SetRange("No.", ItemNo);
        SalesInvoiceLine.SetFilter("Posting Date", '>=%1', FromDate);
        SalesInvoiceLine.SetLoadFields("Sell-to Customer No.");
        if SalesInvoiceLine.FindSet() then
            repeat
                CustNo := SalesInvoiceLine."Sell-to Customer No.";
                if (CustNo <> '') and (not CustomerNos.Contains(CustNo)) then
                    CustomerNos.Add(CustNo);
            until SalesInvoiceLine.Next() = 0;
    end;
}
