namespace MsdsDispatch.Setup;

using Microsoft.Foundation.Address;
using System.Globalization;

tableextension 50512 "MSDS Country/Region Ext" extends "Country/Region"
{
    fields
    {
        field(50500; "MSDS Language Code"; Code[10])
        {
            Caption = 'MSDS Language Code';
            DataClassification = CustomerContent;
            TableRelation = Language;
        }
    }
}
