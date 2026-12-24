namespace MsdsDispatch.Documents;

codeunit 50527 "MSDS Expiry Check"
{
    trigger OnRun()
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        SDSVersion.SetRange(Status, SDSVersion.Status::Active);
        SDSVersion.SetFilter("Valid Until", '<>%1&<%2', 0D, Today());
        SDSVersion.ModifyAll(Status, SDSVersion.Status::Expired);
    end;
}
