namespace MsdsDispatch.Dispatch;

using MsdsDispatch.Senders;
using MsdsDispatch.Setup;

codeunit 50524 "MSDS Process Dispatch"
{
    TableNo = "MSDS Dispatch";

    trigger OnRun()
    var
        MSDSSetup: Record "MSDS Setup";
        Sender: Interface "MSDS Sender";
        ErrorText: Text;
    begin
        MSDSSetup.GetSetup();
        Sender := MSDSSetup."Sender Type";
        if not Sender.Send(Rec, ErrorText) then
            Error(ErrorText);

        Rec.Status := Rec.Status::Sent;
        Rec."Sent At" := CurrentDateTime();
        Rec."Error Text" := '';
        Rec."Next Retry At" := 0DT;
        Rec.Modify();
    end;
}
