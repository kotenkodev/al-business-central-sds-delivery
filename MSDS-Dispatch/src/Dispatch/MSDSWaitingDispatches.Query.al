namespace MsdsDispatch.Dispatch;

/// <summary>
/// The failed invoice dispatches that miss an SDS. No read-only DataAccessIntent: the retry follows a change that a
/// replica may not have yet.
/// </summary>
query 50517 "MSDS Waiting Dispatches"
{
    Caption = 'MSDS Waiting Dispatches';
    QueryType = Normal;

    elements
    {
        dataitem(DispatchLine; "MSDS Dispatch Line")
        {
            DataItemTableFilter = "Line Status" = const(Missing);

            filter(ItemNoFilter; "Item No.")
            {
            }
            filter(SDSNoFilter; "SDS No.")
            {
            }

            dataitem(Dispatch; "MSDS Dispatch")
            {
                DataItemLink = "Entry No." = DispatchLine."Dispatch Entry No.";
                DataItemTableFilter = Status = const(Failed), Reason = const(Invoice);
                SqlJoinType = InnerJoin;

                filter(LanguageCodeFilter; "Language Code")
                {
                }
                column(EntryNo; "Entry No.")
                {
                }
                column(MissingLines)
                {
                    Method = Count;
                }
            }
        }
    }
}
