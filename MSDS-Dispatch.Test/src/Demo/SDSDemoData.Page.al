namespace SdsDispatch.Test.Demo;

page 50560 "SDS Demo Data"
{
    PageType = Card;
    ApplicationArea = All;
    UsageCategory = Administration;
    Caption = 'SDS Demo Data (Debug)';
    InsertAllowed = false;
    ModifyAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(Status)
            {
                Caption = 'Demo Data Status';

                field(LastResult; LastResultText)
                {
                    Caption = 'Last Action Result';
                    ToolTip = 'Displays the result of the last demo data action.';
                    Editable = false;
                    MultiLine = true;
                }
            }
            group(EdgeCases)
            {
                Caption = 'Seeded Edge-Case Scenarios';

                label(ItemsInfo)
                {
                    Caption = 'Items: CHEM-001 (Active), CHEM-002 (Expiry), CHEM-003 (Missing/Draft), CHEM-004 (Update), NONCHEM-001 (Non-SDS).';
                }
                label(CustomersInfo)
                {
                    Caption = 'Customers: CUST-EN-OK (ENU), CUST-DE-OK (DEU), CUST-FALLBACK (UKR), CUST-NO-EMAIL (Blank Email), CUST-DISABLED (Opt-out).';
                }
                label(InvoicesInfo)
                {
                    Caption = 'Draft Invoices: SDS-DEMO-INV-1..4 covering deduplication, mixed items, missing SDS, missing email, and language fallback.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(SeedAllData)
            {
                Caption = 'Seed All Demo Data';
                ToolTip = 'Creates sample languages, chemical and non-chemical items, edge-case customers, and draft sales invoices.';
                Image = CreateDocument;
                Promoted = true;

                trigger OnAction()
                var
                    SDSDemoData: Codeunit "SDS Demo Data";
                begin
                    LastResultText := SDSDemoData.SeedAll();
                    Message(LastResultText);
                end;
            }
            action(DownloadDummyPdf)
            {
                Caption = 'Download Sample Dummy PDF';
                ToolTip = 'Generates and downloads a minimal valid PDF file for testing SDS document uploads.';
                Image = ExportFile;
                Promoted = true;

                trigger OnAction()
                var
                    SDSDemoData: Codeunit "SDS Demo Data";
                begin
                    SDSDemoData.DownloadSamplePdf('CHEM-001_ENU', '1.0');
                end;
            }
            action(ClearData)
            {
                Caption = 'Clear Demo Data';
                ToolTip = 'Removes the demo items, customers, and unposted demo invoices.';
                Image = Delete;
                Promoted = true;

                trigger OnAction()
                var
                    SDSDemoData: Codeunit "SDS Demo Data";
                begin
                    if not Confirm(ClearDemoDataQst) then
                        exit;
                    LastResultText := SDSDemoData.ClearDemoData();
                    Message(LastResultText);
                end;
            }
        }
    }

    var
        LastResultText: Text;
        ClearDemoDataQst: Label 'Delete all SDS demo items, customers, and unposted demo invoices?';
}
