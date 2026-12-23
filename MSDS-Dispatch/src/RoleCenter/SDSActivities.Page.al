namespace SdsDispatch.RoleCenter;

using SdsDispatch.Dispatch;
using SdsDispatch.Documents;
using SdsDispatch.Setup;

page 50543 "SDS Activities"
{
    Caption = 'SDS Overview';
    PageType = CardPart;
    SourceTable = "SDS Activities Cue";
    ApplicationArea = All;
    RefreshOnActivate = true;

    layout
    {
        area(content)
        {
            cuegroup(SDSQueue)
            {
                Caption = 'SDS Dispatches & Documents';
                field("Failed Dispatches"; Rec."Failed Dispatches")
                {
                    ApplicationArea = All;
                    StyleExpr = FailedStyle;
                    ToolTip = 'Specifies the number of failed SDS dispatches.';

                    trigger OnDrillDown()
                    var
                        Dispatch: Record "SDS Dispatch";
                    begin
                        Dispatch.SetRange(Status, Dispatch.Status::Failed);
                        Page.Run(Page::"SDS Dispatch List", Dispatch);
                    end;
                }
                field("Queued Dispatches"; Rec."Queued Dispatches")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of queued SDS dispatches.';

                    trigger OnDrillDown()
                    var
                        Dispatch: Record "SDS Dispatch";
                    begin
                        Dispatch.SetRange(Status, Dispatch.Status::Queued);
                        Page.Run(Page::"SDS Dispatch List", Dispatch);
                    end;
                }
                field("Sent Today"; SentTodayCount)
                {
                    Caption = 'Sent Today';
                    ApplicationArea = All;
                    Style = Favorable;
                    ToolTip = 'Specifies the number of SDS dispatches sent today.';

                    trigger OnDrillDown()
                    var
                        Dispatch: Record "SDS Dispatch";
                    begin
                        FilterSentToday(Dispatch);
                        Page.Run(Page::"SDS Dispatch List", Dispatch);
                    end;
                }
                field("Expired SDS"; Rec."Expired SDS")
                {
                    ApplicationArea = All;
                    StyleExpr = ExpiredStyle;
                    ToolTip = 'Specifies the number of expired SDS documents.';

                    trigger OnDrillDown()
                    var
                        SDSDocument: Record "SDS Document";
                    begin
                        SDSDocument.SetRange(Status, SDSDocument.Status::Expired);
                        Page.Run(Page::"SDS Document List", SDSDocument);
                    end;
                }
                field("Expiring Soon SDS"; ExpiringSoonCount)
                {
                    Caption = 'Expiring Soon SDS';
                    ApplicationArea = All;
                    StyleExpr = ExpiringStyle;
                    ToolTip = 'Specifies the number of active SDS documents expiring soon.';

                    trigger OnDrillDown()
                    var
                        SDSDocument: Record "SDS Document";
                    begin
                        FilterExpiringSoon(SDSDocument);
                        Page.Run(Page::"SDS Document List", SDSDocument);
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
        Dispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
    begin
        FilterSentToday(Dispatch);
        Dispatch.ReadIsolation := IsolationLevel::ReadUncommitted;
        SentTodayCount := Dispatch.Count();

        FilterExpiringSoon(SDSDocument);
        SDSDocument.ReadIsolation := IsolationLevel::ReadUncommitted;
        ExpiringSoonCount := SDSDocument.Count();

        FailedStyle := GetAlertStyle(Rec."Failed Dispatches", 'Unfavorable');
        ExpiredStyle := GetAlertStyle(Rec."Expired SDS", 'Unfavorable');
        ExpiringStyle := GetAlertStyle(ExpiringSoonCount, 'Ambiguous');
    end;

    local procedure FilterSentToday(var Dispatch: Record "SDS Dispatch")
    begin
        Dispatch.SetRange(Status, Dispatch.Status::Sent);
        Dispatch.SetRange("Sent At", CreateDateTime(Today(), 0T), CreateDateTime(Today(), 235959.999T));
    end;

    local procedure FilterExpiringSoon(var SDSDocument: Record "SDS Document")
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
        SDSDocument.SetRange(Status, SDSDocument.Status::Active);
        SDSDocument.SetRange("Valid Until", Today(), Today() + SDSSetup."Warning Days");
    end;

    local procedure GetAlertStyle(CountValue: Integer; AlertStyle: Text): Text
    begin
        if CountValue > 0 then
            exit(AlertStyle);
        exit('None');
    end;
}
