namespace MsdsDispatch.Dispatch;

using Microsoft.Inventory.Item;
using Microsoft.Sales.History;

query 50548 "MSDS Invoice MSDS Items"
{
    Caption = 'MSDS Invoice MSDS Items';
    QueryType = Normal;
    DataAccessIntent = ReadOnly;

    elements
    {
        dataitem(SalesInvoiceLine; "Sales Invoice Line")
        {
            DataItemTableFilter = Type = const(Item);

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
