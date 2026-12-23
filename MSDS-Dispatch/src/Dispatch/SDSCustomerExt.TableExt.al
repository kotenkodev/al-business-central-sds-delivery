namespace SdsDispatch.Dispatch;

using Microsoft.Sales.Customer;

tableextension 50504 "SDS Customer Ext" extends Customer
{
    fields
    {
        field(50500; "SDS Dispatch Enabled"; Boolean)
        {
            Caption = 'SDS Dispatch Enabled';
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
