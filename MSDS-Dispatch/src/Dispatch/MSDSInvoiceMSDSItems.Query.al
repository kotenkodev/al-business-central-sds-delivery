namespace MsdsDispatch.Dispatch;

using Microsoft.Inventory.Item;
using Microsoft.Sales.History;

query 50548 "MSDS Invoice MSDS Items"
{
    InherentPermissions = X;
    InherentEntitlements = X;
    Caption = 'MSDS Invoice MSDS Items';
    QueryType = Normal;
    DataAccessIntent = ReadOnly;

    elements
    {
        dataitem(SalesInvoiceLine; "Sales Invoice Line")
        {
            // Posting also writes the order lines that are not invoiced, with quantity 0.
            DataItemTableFilter = Type = const(Item), Quantity = filter(> 0);

            filter(DocumentNoFilter; "Document No.")
            {
            }
            column(ItemNo; "No.")
            {
            }

            dataitem(Item; Item)
            {
                DataItemLink = "No." = SalesInvoiceLine."No.";
                DataItemTableFilter = "MSDS Required" = const(true);
                SqlJoinType = InnerJoin;
            }
        }
    }
}
