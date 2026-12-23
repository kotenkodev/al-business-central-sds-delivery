namespace MsdsDispatch.Setup;

using Microsoft.Foundation.Address;

pageextension 50513 "MSDS Countries/Regions Ext" extends "Countries/Regions"
{
    layout
    {
        addafter(Name)
        {
            field("MSDS Language Code"; Rec."MSDS Language Code")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies the language of the MSDS documents sent for deliveries to this country or region. If it is blank, MSDS dispatches for the country fail.';
            }
        }
    }
}
