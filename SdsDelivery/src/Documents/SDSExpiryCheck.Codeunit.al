namespace SdsDelivery.Documents;

codeunit 50527 "SDS Expiry Check"
{
    trigger OnRun()
    var
        SDSDocument: Record "SDS Document";
    begin
        SDSDocument.SetRange(Status, SDSDocument.Status::Active);
        SDSDocument.SetFilter("Valid Until", '<>%1&<%2', 0D, Today());

        SDSDocument.ModifyAll(Status, SDSDocument.Status::Expired);

    end;
}
