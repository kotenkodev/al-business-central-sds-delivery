codeunit 50556 "SDS Test Permissions"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure PostInvoiceWithoutSDSPermissions()
    begin
    end;

    [Test]
    procedure ViewUserCannotChangeDocuments()
    begin
    end;
}
