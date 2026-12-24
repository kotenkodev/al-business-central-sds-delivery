namespace MsdsDispatch.RoleCenter;

using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Setup;

page 50543 "MSDS Activities"
{
    Caption = 'MSDS Overview';
    PageType = CardPart;
    SourceTable = "MSDS Activities Cue";
    ApplicationArea = All;
    RefreshOnActivate = true;

    layout
    {
        area(content)
        {
            cuegroup(MSDSQueue)
            {
                Caption = 'MSDS Dispatches & Documents';
                field("Failed Dispatches"; Rec."Failed Dispatches")
                {
                    ApplicationArea = All;
                    StyleExpr = FailedStyle;
                    ToolTip = 'Specifies the number of failed MSDS dispatches.';

                    trigger OnDrillDown()
                    var
                        Dispatch: Record "MSDS Dispatch";
                    begin
                        Dispatch.SetRange(Status, Dispatch.Status::Failed);
                        Page.Run(Page::"MSDS Dispatch List", Dispatch);
                    end;
                }
                field("Queued Dispatches"; Rec."Queued Dispatches")
                {
                    ApplicationArea = All;
                    StyleExpr = QueuedStyle;
                    ToolTip = 'Specifies the number of queued MSDS dispatches. The number is red when sending has stopped: the background job does not run, or a dispatch has waited for more than an hour.';

                    trigger OnDrillDown()
                    var
                        Dispatch: Record "MSDS Dispatch";
                    begin
                        Dispatch.SetRange(Status, Dispatch.Status::Queued);
                        Page.Run(Page::"MSDS Dispatch List", Dispatch);
                    end;
                }
                field("Sent Today"; SentTodayCount)
                {
                    Caption = 'Sent Today';
                    ApplicationArea = All;
                    Style = Favorable;
                    ToolTip = 'Specifies the number of MSDS dispatches sent today.';

                    trigger OnDrillDown()
                    var
                        Dispatch: Record "MSDS Dispatch";
                    begin
                        FilterSentToday(Dispatch);
                        Page.Run(Page::"MSDS Dispatch List", Dispatch);
                    end;
                }
                field("Expired MSDS"; Rec."Expired MSDS")
                {
                    ApplicationArea = All;
                    StyleExpr = ExpiredStyle;
                    ToolTip = 'Specifies the number of expired MSDS documents.';

                    trigger OnDrillDown()
                    var
                        MSDSDocument: Record "MSDS Document";
                    begin
                        MSDSDocument.SetRange(Status, MSDSDocument.Status::Expired);
                        Page.Run(Page::"MSDS Document List", MSDSDocument);
                    end;
                }
                field("Expiring Soon MSDS"; ExpiringSoonCount)
                {
                    Caption = 'Expiring Soon MSDS';
                    ApplicationArea = All;
                    StyleExpr = ExpiringStyle;
                    ToolTip = 'Specifies the number of active MSDS documents expiring soon.';

                    trigger OnDrillDown()
                    var
                        MSDSDocument: Record "MSDS Document";
                    begin
                        FilterExpiringSoon(MSDSDocument);
                        Page.Run(Page::"MSDS Document List", MSDSDocument);
                    end;
                }
            }
        }
    }
    var
        ExpiringSoonCount: Integer;
        SentTodayCount: Integer;
        ExpiredStyle: Text;
        ExpiringStyle: Text;
        FailedStyle: Text;
        QueuedStyle: Text;

    trigger OnOpenPage()
    begin
        Rec.Reset();
        if not Rec.Get() then begin
            Rec.Init();
            Rec.Insert();
        end;
    end;

    trigger OnAfterGetRecord()
    var
        Dispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
    begin
        FilterSentToday(Dispatch);
        Dispatch.ReadIsolation := IsolationLevel::ReadUncommitted;
        SentTodayCount := Dispatch.Count();

        FilterExpiringSoon(MSDSDocument);
        MSDSDocument.ReadIsolation := IsolationLevel::ReadUncommitted;
        ExpiringSoonCount := MSDSDocument.Count();

        QueuedStyle := 'None';
        if MSDSDispatchProcessor.IsSendingStopped(CurrentDateTime()) then
            QueuedStyle := 'Unfavorable';
        FailedStyle := GetAlertStyle(Rec."Failed Dispatches", 'Unfavorable');
        ExpiredStyle := GetAlertStyle(Rec."Expired MSDS", 'Unfavorable');
        ExpiringStyle := GetAlertStyle(ExpiringSoonCount, 'Ambiguous');
    end;

    local procedure FilterSentToday(var Dispatch: Record "MSDS Dispatch")
    begin
        Dispatch.SetRange(Status, Dispatch.Status::Sent);
        Dispatch.SetRange("Sent At", CreateDateTime(Today(), 0T), CreateDateTime(Today(), 235959.999T));
    end;

    local procedure FilterExpiringSoon(var MSDSDocument: Record "MSDS Document")
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        MSDSDocument.SetRange(Status, MSDSDocument.Status::Active);
        MSDSDocument.SetRange("Valid Until", Today(), Today() + MSDSSetup."Warning Days");
    end;

    local procedure GetAlertStyle(CountValue: Integer; AlertStyle: Text): Text
    begin
        if CountValue > 0 then
            exit(AlertStyle);
        exit('None');
    end;
}
