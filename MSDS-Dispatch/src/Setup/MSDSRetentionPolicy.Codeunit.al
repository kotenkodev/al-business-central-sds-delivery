namespace MsdsDispatch.Setup;

using MsdsDispatch.Dispatch;
using System.DataAdministration;

codeunit 50549 "MSDS Retention Policy"
{
    procedure RegisterRetentionPolicy()
    var
        MSDSDispatch: Record "MSDS Dispatch";
        RetenPolAllowedTables: Codeunit "Reten. Pol. Allowed Tables";
        RecRef: RecordRef;
        TableFilters: JsonArray;
    begin
        MSDSDispatch.SetFilter(
            Status,
            '%1|%2',
            MSDSDispatch.Status::Sent,
            MSDSDispatch.Status::Skipped);
        RecRef.GetTable(MSDSDispatch);

        RetenPolAllowedTables.AddTableFilterToJsonArray(
            TableFilters,
            Enum::"Retention Period Enum"::"1 Year",
            MSDSDispatch.FieldNo("Created At"),
            true,
            false,
            RecRef);

        RetenPolAllowedTables.AddAllowedTable(
            Database::"MSDS Dispatch",
            MSDSDispatch.FieldNo("Created At"),
            TableFilters);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Reten. Pol. Allowed Tables", 'OnRefreshAllowedTables', '', false, false)]
    local procedure HandleOnRefreshAllowedTables()
    begin
        RegisterRetentionPolicy();
    end;
}
