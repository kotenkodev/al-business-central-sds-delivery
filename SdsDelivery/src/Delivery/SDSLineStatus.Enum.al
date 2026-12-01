namespace SdsDelivery.Delivery;

enum 50509 "SDS Line Status"
{

    value(0; Ready)
    {
        Caption = 'Ready';
    }
    value(1; Missing)
    {
        Caption = 'Missing';
    }
    value(2; Expired)
    {
        Caption = 'Expired';
    }

}
