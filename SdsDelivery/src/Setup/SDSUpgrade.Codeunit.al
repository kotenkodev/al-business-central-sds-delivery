namespace SdsDelivery.Setup;

using System.Upgrade;

codeunit 50545 "SDS Upgrade"
{
    Subtype = Upgrade;


    trigger OnUpgradePerCompany()
    var
        SDSInstall: Codeunit "SDS Install";
        UpgradeTag: Codeunit "Upgrade Tag";
    begin
        if UpgradeTag.HasUpgradeTag(GetEnsureJobQueueEntriesTag()) then
            exit;

        SDSInstall.EnsureJobQueueEntries();
        UpgradeTag.SetUpgradeTag(GetEnsureJobQueueEntriesTag());
    end;

    procedure GetEnsureJobQueueEntriesTag(): Code[250]
    begin
        exit('UniquePublisher-SDS-EnsureJobQueueEntries-20261202');
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Upgrade Tag", 'OnGetPerCompanyUpgradeTags', '', false, false)]
    local procedure RegisterPerCompanyTags(var PerCompanyUpgradeTags: List of [Code[250]])
    begin
        PerCompanyUpgradeTags.Add(GetEnsureJobQueueEntriesTag());
    end;

}
