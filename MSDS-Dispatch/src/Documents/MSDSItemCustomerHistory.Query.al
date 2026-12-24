namespace MsdsDispatch.Documents;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;

/// <summary>
/// The customers who were invoiced an item of a Safety Data Sheet, and which item it was.
/// </summary>
query 50525 "MSDS Item Customer History"
{
    Caption = 'MSDS Item Customer History';
    QueryType = Normal;
    DataAccessIntent = ReadOnly;

    elements
    {
        dataitem(ItemSDS; "MSDS Item SDS")
        {
            filter(SDSNoFilter; "SDS No.")
            {
            }
            column(ItemNo; "Item No.")
            {
            }

            dataitem(Item; Item)
            {
                DataItemLink = "No." = ItemSDS."Item No.";
                DataItemTableFilter = "MSDS Required" = const(true);
                SqlJoinType = InnerJoin;

                dataitem(SalesInvoiceLine; "Sales Invoice Line")
                {
                    DataItemLink = "No." = Item."No.";
                    // Posting also writes the order lines that are not invoiced, with quantity 0.
                    DataItemTableFilter = Type = const(Item), Quantity = filter(> 0);
                    SqlJoinType = InnerJoin;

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
    }
}
