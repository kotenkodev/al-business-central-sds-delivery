namespace MsdsDispatch.Setup;

codeunit 50547 "MSDS Telemetry"
{
    var
        DispatchSentMsg: Label 'MSDS dispatch sent', Locked = true;
        DispatchRetryMsg: Label 'MSDS dispatch failed, will retry', Locked = true;
        DispatchFailedMsg: Label 'MSDS dispatch permanently failed', Locked = true;

    procedure LogDispatchSent(DispatchEntryNo: Integer; Reason: Text)
    var
        Dimensions: Dictionary of [Text, Text];
    begin
        Dimensions.Add('DispatchEntryNo', Format(DispatchEntryNo, 0, 9));
        Dimensions.Add('Reason', Reason);

        Session.LogMessage('MSDS-0001', DispatchSentMsg, Verbosity::Normal, DataClassification::SystemMetadata, TelemetryScope::All, Dimensions);
    end;

    procedure LogDispatchFailed(DispatchEntryNo: Integer; RetryCount: Integer; IsPermanentFailure: Boolean)
    var
        Dimensions: Dictionary of [Text, Text];
    begin
        Dimensions.Add('DispatchEntryNo', Format(DispatchEntryNo, 0, 9));
        Dimensions.Add('RetryCount', Format(RetryCount, 0, 9));
        Dimensions.Add('IsPermanentFailure', Format(IsPermanentFailure, 0, 9));

        if IsPermanentFailure then
            Session.LogMessage('MSDS-0003', DispatchFailedMsg, Verbosity::Error, DataClassification::SystemMetadata, TelemetryScope::All, Dimensions)
        else
            Session.LogMessage('MSDS-0002', DispatchRetryMsg, Verbosity::Warning, DataClassification::SystemMetadata, TelemetryScope::All, Dimensions);
    end;
}
