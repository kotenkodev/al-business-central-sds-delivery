namespace SdsDelivery.RoleCenter;

using Microsoft.Finance.RoleCenters;

pageextension 50544 "SDS Business Mgr RC Ext" extends "Business Manager Role Center"
{
    layout
    {
        addfirst(RoleCenter)
        {
            part(SDSActivities; "SDS Activities")
            {
                ApplicationArea = All;
            }
        }
    }
}
