namespace SdsDelivery.Delivery;

enum 50507 "SDS Delivery Status"
{

    value(0; Queued)
    {
        Caption = 'Queued';
    }
    value(1; Sent)
    {
        Caption = 'Sent';
    }
    value(2; Failed)
    {
        Caption = 'Failed';
    }
    value(3; Skipped)
    {
        Caption = 'Skipped';
    }
    value(4; Processing)
    {
        Caption = 'Processing';
    }
}
