namespace SdsDelivery.Setup;

using SdsDelivery.Delivery;
using System.DataAdministration;

codeunit 50549 "SDS Retention Policy"
{
    procedure RegisterRetentionPolicy()
    var
        SDSDelivery: Record "SDS Delivery";
        RetenPolAllowedTables: Codeunit "Reten. Pol. Allowed Tables";
        RecRef: RecordRef;
        TableFilters: JsonArray;
    begin
        SDSDelivery.SetFilter(
            Status,
            '%1|%2',
            SDSDelivery.Status::Sent,
            SDSDelivery.Status::Skipped);
        RecRef.GetTable(SDSDelivery);

        RetenPolAllowedTables.AddTableFilterToJsonArray(
            TableFilters,
            Enum::"Retention Period Enum"::"1 Year",
            SDSDelivery.FieldNo("Created At"),
            true,
            false,
            RecRef);

        RetenPolAllowedTables.AddAllowedTable(
            Database::"SDS Delivery",
            SDSDelivery.FieldNo("Created At"),
            TableFilters);
    end;

    [EventSubscriber(ObjectType::Codeunit, Codeunit::"Reten. Pol. Allowed Tables", 'OnRefreshAllowedTables', '', false, false)]
    local procedure HandleOnRefreshAllowedTables()
    begin
        RegisterRetentionPolicy();
    end;
}
