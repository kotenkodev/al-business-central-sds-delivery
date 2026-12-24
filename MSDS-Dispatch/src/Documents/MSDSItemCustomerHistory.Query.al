namespace MsdsDispatch.Documents;

using Microsoft.Sales.Customer;
using Microsoft.Sales.History;

query 50525 "MSDS Item Customer History"
{
    Caption = 'MSDS Item Customer History';
    QueryType = Normal;
    DataAccessIntent = ReadOnly;

    elements
    {
        dataitem(SalesInvoiceLine; "Sales Invoice Line")
        {
            // Posting also writes the order lines that are not invoiced, with quantity 0.
            DataItemTableFilter = Type = const(Item), Quantity = filter(> 0);

            filter(ItemNoFilter; "No.")
            {
            }
            filter(PostingDateFilter; "Posting Date")
            {
            }

            dataitem(SalesInvoiceHeader; "Sales Invoice Header")
            {
                DataItemLink = "No." = SalesInvoiceLine."Document No.";
                SqlJoinType = InnerJoin;

                column(SellToCustomerNo; "Sell-to Customer No.")
                {
                }
                column(ShipToCountryCode; "Ship-to Country/Region Code")
                {
                }
                column(SellToCountryCode; "Sell-to Country/Region Code")
                {
                }

                dataitem(Customer; Customer)
                {
                    DataItemLink = "No." = SalesInvoiceHeader."Sell-to Customer No.";
                    DataItemTableFilter = "MSDS Dispatch Enabled" = const(true);
                    SqlJoinType = InnerJoin;

                    column(CustomerEmail; "E-Mail")
                    {
                    }
                    column(CustomerCountryCode; "Country/Region Code")
                    {
                    }
                }
            }
        }
    }
}
