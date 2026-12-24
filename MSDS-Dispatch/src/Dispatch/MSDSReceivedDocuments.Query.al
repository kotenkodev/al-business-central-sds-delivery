namespace MsdsDispatch.Dispatch;

/// <summary>
/// The documents that were sent to a customer. No read-only DataAccessIntent: a replica may not have the last sent
/// dispatch yet, and the customer would get the same document twice.
/// </summary>
query 50518 "MSDS Received Documents"
{
    InherentPermissions = X;
    InherentEntitlements = X;
    Caption = 'MSDS Received Documents';
    QueryType = Normal;

    elements
    {
        dataitem(Dispatch; "MSDS Dispatch")
        {
            DataItemTableFilter = Status = const(Sent);

            filter(CustomerNoFilter; "Customer No.")
            {
            }

            dataitem(DispatchLine; "MSDS Dispatch Line")
            {
                DataItemLink = "Dispatch Entry No." = Dispatch."Entry No.";
                DataItemTableFilter = "Line Status" = const(Ready);
                SqlJoinType = InnerJoin;

                column(DocumentEntryNo; "MSDS Document Entry No.")
                {
                }
                column(SentLines)
                {
                    Method = Count;
                }
            }
        }
    }
}
