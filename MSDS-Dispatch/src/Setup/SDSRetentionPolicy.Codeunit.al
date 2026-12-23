namespace SdsDispatch.Setup;

using SdsDispatch.Dispatch;
using System.DataAdministration;

codeunit 50549 "SDS Retention Policy"
{
    procedure RegisterRetentionPolicy()
    var
        SDSDispatch: Record "SDS Dispatch";
        RetenPolAllowedTables: Codeunit "Reten. Pol. Allowed Tables";
        RecRef: RecordRef;
        TableFilters: JsonArray;
    begin
        SDSDispatch.SetFilter(
            Status,
            '%1|%2',
            SDSDispatch.Status::Sent,
            SDSDispatch.Status::Skipped);
        RecRef.GetTable(SDSDispatch);

        RetenPolAllowedTables.AddTableFilterToJsonArray(
            TableFilters,
            Enum::"Retention Period Enum"::"1 Year",
            SDSDispatch.FieldNo("Created At"),
            true,
            false,
            RecRef);

        RetenPolAllowedTables.AddAllowedTable(
            Database::"SDS Dispatch",
            SDSDispatch.FieldNo("Created At"),
            TableFilters);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Reten. Pol. Allowed Tables", 'OnRefreshAllowedTables', '', false, false)]
    local procedure HandleOnRefreshAllowedTables()
    begin
        RegisterRetentionPolicy();
    end;
}
