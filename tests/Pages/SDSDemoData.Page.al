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
                    ApplicationArea = All;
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
                    ApplicationArea = All;
                    Caption = 'Items: CHEM-001 (Active), CHEM-002 (Expiry), CHEM-003 (Missing/Draft), CHEM-004 (Update), NONCHEM-001 (Non-SDS).';
                }
                label(CustomersInfo)
                {
                    ApplicationArea = All;
                    Caption = 'Customers: CUST-EN-OK (ENU), CUST-DE-OK (DEU), CUST-FALLBACK (UKR), CUST-NO-EMAIL (Blank Email), CUST-DISABLED (Opt-out).';
                }
                label(InvoicesInfo)
                {
                    ApplicationArea = All;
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
                ApplicationArea = All;
                Caption = 'Seed All Demo Data';
                ToolTip = 'Creates sample languages, chemical and non-chemical items, edge-case customers, and draft sales invoices.';
                Image = CreateDocument;
                Promoted = true;
                PromotedCategory = Process;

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
                ApplicationArea = All;
                Caption = 'Download Sample Dummy PDF';
                ToolTip = 'Generates and downloads a minimal valid PDF file for testing SDS document uploads.';
                Image = ExportFile;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    SDSDemoData: Codeunit "SDS Demo Data";
                begin
                    SDSDemoData.DownloadSamplePdf('CHEM-001_ENU', '1.0');
                end;
            }
            action(ClearData)
            {
                ApplicationArea = All;
                Caption = 'Clear Demo Data';
                ToolTip = 'Removes the demo items, customers, and unposted demo invoices.';
                Image = Delete;
                Promoted = true;
                PromotedCategory = Process;

                trigger OnAction()
                var
                    SDSDemoData: Codeunit "SDS Demo Data";
                begin
                    if not Confirm('Delete all SDS demo items, customers, and unposted demo invoices?') then
                        exit;
                    LastResultText := SDSDemoData.ClearDemoData();
                    Message(LastResultText);
                end;
            }
        }
    }

    var
        LastResultText: Text;
}
