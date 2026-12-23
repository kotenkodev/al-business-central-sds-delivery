namespace MsdsDispatch.RoleCenter;

using Microsoft.Finance.RoleCenters;

pageextension 50544 "MSDS Business Mgr RC Ext" extends "Business Manager Role Center"
{
    layout
    {
        addfirst(RoleCenter)
        {
            part(MSDSActivities; "MSDS Activities")
            {
                ApplicationArea = All;
            }
        }
    }
}
