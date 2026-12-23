namespace MsdsDispatch.Documents;

codeunit 50527 "MSDS Expiry Check"
{
    trigger OnRun()
    var
        MSDSDocument: Record "MSDS Document";
    begin
        MSDSDocument.SetRange(Status, MSDSDocument.Status::Active);
        MSDSDocument.SetFilter("Valid Until", '<>%1&<%2', 0D, Today());
        MSDSDocument.ModifyAll(Status, MSDSDocument.Status::Expired);
    end;
}
