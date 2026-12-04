namespace SdsDelivery.RoleCenter;

using SdsDelivery.Delivery;
using SdsDelivery.Documents;
using SdsDelivery.Setup;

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
                        Delivery: Record "SDS Delivery";
                    begin
                        Delivery.SetRange(Status, Delivery.Status::Failed);
                        Page.Run(Page::"SDS Delivery List", Delivery);
                    end;
                }
                field("Queued Dispatches"; Rec."Queued Dispatches")
                {
                    ApplicationArea = All;
                    ToolTip = 'Specifies the number of queued SDS dispatches.';

                    trigger OnDrillDown()
                    var
                        Delivery: Record "SDS Delivery";
                    begin
                        Delivery.SetRange(Status, Delivery.Status::Queued);
                        Page.Run(Page::"SDS Delivery List", Delivery);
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
                        Delivery: Record "SDS Delivery";
                    begin
                        Delivery.SetRange(Status, Delivery.Status::Sent);
                        Delivery.SetRange("Sent At", CreateDateTime(Today(), 0T), CreateDateTime(Today(), 235959T));
                        Page.Run(Page::"SDS Delivery List", Delivery);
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
                        SDSSetup: Record "SDS Setup";
                    begin
                        SDSSetup.GetSetup();
                        SDSDocument.SetRange(Status, SDSDocument.Status::Active);
                        SDSDocument.SetRange("Valid Until", Today(), Today() + SDSSetup."Warning Days");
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
        Delivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();

        Delivery.SetRange(Status, Delivery.Status::Sent);
        Delivery.SetRange("Sent At", CreateDateTime(Today(), 0T), CreateDateTime(Today(), 235959T));
        Delivery.ReadIsolation := IsolationLevel::ReadUncommitted;
        SentTodayCount := Delivery.Count();

        SDSDocument.SetRange(Status, SDSDocument.Status::Active);
        SDSDocument.SetRange("Valid Until", Today(), Today() + SDSSetup."Warning Days");
        SDSDocument.ReadIsolation := IsolationLevel::ReadUncommitted;
        ExpiringSoonCount := SDSDocument.Count();

        FailedStyle := GetAlertStyle(Rec."Failed Dispatches", 'Unfavorable');
        ExpiredStyle := GetAlertStyle(Rec."Expired SDS", 'Unfavorable');
        ExpiringStyle := GetAlertStyle(ExpiringSoonCount, 'Ambiguous');
    end;

    local procedure GetAlertStyle(CountValue: Integer; AlertStyle: Text): Text
    begin
        if CountValue > 0 then
            exit(AlertStyle);
        exit('None');
    end;
}
