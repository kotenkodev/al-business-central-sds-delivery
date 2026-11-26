codeunit 50555 "SDS Test Update"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure ActivateNewVersionCreatesUpdateDeliveries()
    begin
    end;

    [Test]
    procedure FirstActivationCreatesNoUpdateDeliveries()
    begin
    end;

    [Test]
    procedure OnlyCustomersFromLast12MonthsGetUpdate()
    begin
    end;

    [Test]
    procedure CustomerWithDeliveryDisabledGetsNoUpdate()
    begin
    end;
}
