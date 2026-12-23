namespace MsdsDispatch.Dispatch;

using Microsoft.Sales.Customer;

tableextension 50504 "MSDS Customer Ext" extends Customer
{
    fields
    {
        field(50500; "MSDS Dispatch Enabled"; Boolean)
        {
            Caption = 'MSDS Dispatch Enabled';
            DataClassification = CustomerContent;
        }
        field(50501; "MSDS Recipient Email"; Text[80])
        {
            Caption = 'MSDS Recipient Email';
            DataClassification = EndUserIdentifiableInformation;
            ExtendedDatatype = Email;
        }
    }
}
