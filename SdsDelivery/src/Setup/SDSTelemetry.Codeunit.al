namespace SdsDelivery.Setup;

codeunit 50547 "SDS Telemetry"
{
    var
        DeliverySentMsg: Label 'SDS delivery sent', Locked = true;
        DeliveryRetryMsg: Label 'SDS delivery failed, will retry', Locked = true;
        DeliveryFailedMsg: Label 'SDS delivery permanently failed', Locked = true;

    procedure LogDeliverySent(DeliveryEntryNo: Integer; Reason: Text)
    var
        Dimensions: Dictionary of [Text, Text];
    begin
        Dimensions.Add('DeliveryEntryNo', Format(DeliveryEntryNo, 0, 9));
        Dimensions.Add('Reason', Reason);

        Session.LogMessage('SDS-0001', DeliverySentMsg, Verbosity::Normal, DataClassification::SystemMetadata, TelemetryScope::All, Dimensions);
    end;

    procedure LogDeliveryFailed(DeliveryEntryNo: Integer; RetryCount: Integer; IsPermanentFailure: Boolean)
    var
        Dimensions: Dictionary of [Text, Text];
    begin
        Dimensions.Add('DeliveryEntryNo', Format(DeliveryEntryNo, 0, 9));
        Dimensions.Add('RetryCount', Format(RetryCount, 0, 9));
        Dimensions.Add('IsPermanentFailure', Format(IsPermanentFailure, 0, 9));

        if IsPermanentFailure then
            Session.LogMessage('SDS-0003', DeliveryFailedMsg, Verbosity::Error, DataClassification::SystemMetadata, TelemetryScope::All, Dimensions)
        else
            Session.LogMessage('SDS-0002', DeliveryRetryMsg, Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::All, Dimensions);
    end;
}
