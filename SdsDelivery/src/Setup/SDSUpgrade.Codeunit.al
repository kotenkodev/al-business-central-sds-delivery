namespace SdsDelivery.Setup;

using System.Upgrade;

codeunit 50545 "SDS Upgrade"
{
    Subtype = Upgrade;


    trigger OnUpgradePerCompany()
    var
        SDSInstall: Codeunit "SDS Install";
        SDSRetentionPolicy: Codeunit "SDS Retention Policy";
        UpgradeTag: Codeunit "Upgrade Tag";
    begin
        if not UpgradeTag.HasUpgradeTag(GetEnsureJobQueueEntriesTag()) then begin
            SDSInstall.EnsureJobQueueEntries();
            UpgradeTag.SetUpgradeTag(GetEnsureJobQueueEntriesTag());
        end;

        if not UpgradeTag.HasUpgradeTag(GetRetentionPolicyTag()) then begin
            SDSRetentionPolicy.RegisterRetentionPolicy();
            UpgradeTag.SetUpgradeTag(GetRetentionPolicyTag());
        end;
    end;

    procedure GetEnsureJobQueueEntriesTag(): Code[250]
    begin
        exit('UniquePublisher-SDS-EnsureJobQueueEntries-20261202');
    end;

    procedure GetRetentionPolicyTag(): Code[250]
    begin
        exit('UniquePublisher-SDS-RetentionPolicy-20261204');
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Upgrade Tag", 'OnGetPerCompanyUpgradeTags', '', false, false)]
    local procedure RegisterPerCompanyTags(var PerCompanyUpgradeTags: List of [Code[250]])
    begin
        PerCompanyUpgradeTags.Add(GetEnsureJobQueueEntriesTag());
        PerCompanyUpgradeTags.Add(GetRetentionPolicyTag());
    end;

}
