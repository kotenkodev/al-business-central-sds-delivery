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
    }
}
