namespace SdsDelivery.Delivery;

using Microsoft.Sales.Customer;

tableextension 50504 "SDS Customer Ext" extends Customer
{

    fields
    {
        field(50500; "SDS Delivery Enabled"; Boolean)
        {
            Caption = 'SDS Delivery Enabled';
            DataClassification = CustomerContent;
        }
        field(50501; "SDS Recipient Email"; Text[80])
        {
            Caption = 'SDS Recipient Email';
            DataClassification = EndUserIdentifiableInformation;
            ExtendedDatatype = Email;
        }
    }
}
