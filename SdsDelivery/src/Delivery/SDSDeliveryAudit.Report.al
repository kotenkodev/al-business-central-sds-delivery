namespace SdsDelivery.Delivery;
report 50548 "SDS Delivery Audit"
{
    UsageCategory = ReportsAndAnalysis;
    ApplicationArea = All;
    DefaultRenderingLayout = ExcelLayout;
    Caption = 'SDS Delivery Audit';

    dataset
    {
        dataitem(Delivery; "SDS Delivery")
        {
            DataItemTableView = sorting("Entry No.");
            RequestFilterFields = Status, Reason, "Customer No.", "Sent At";
            column(EntryNo; "Entry No.")
            {
            }
            column(Status; Status)
            {
            }
            column(Reason; Reason)
            {
            }
            column(CustomerNo; "Customer No.")
            {
            }
            column(SentAt; "Sent At")
            {
            }
            column(RetryCount; "Retry Count")
            {
            }
            column(ErrorText; "Error Text")
            {
            }
            dataitem(DeliveryLine; "SDS Delivery Line")
            {
                DataItemLink = "Delivery Entry No." = field("Entry No.");
                DataItemTableView = sorting("Delivery Entry No.", "Line No.");
                column(ItemNo; "Item No.")
                {
                }
                column(VersionNo; "Version No.")
                {
                }
                column(LineStatus; "Line Status")
                {
                }
                column(FileName; "File Name")
                {
                }
            }

        }

    }
    rendering
    {
        layout(ExcelLayout)
        {
            Type = Excel;
            LayoutFile = 'src/Delivery/SDSDeliveryAudit.Report.xlsx';
            Caption = 'SDS Delivery Audit (Excel)';
        }
    }

}
