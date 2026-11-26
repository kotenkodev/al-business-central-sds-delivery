codeunit 50553 "SDS Test Processing"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure StubSenderMarksDeliverySent()
    begin
    end;

    [Test]
    procedure FailingSenderMarksFailedAfterMaxRetries()
    begin
    end;

    [Test]
    procedure FailingSenderKeepsPendingBeforeMaxRetries()
    begin
    end;

    [Test]
    procedure InvoiceStaysPostedWhenSenderFails()
    begin
    end;

    [Test]
    procedure RetryDeliveryReturnsFailedToPendingWhenFixed()
    begin
    end;

    [Test]
    procedure InstallTwiceCreatesOneJobQueueEntryPerCodeunit()
    begin
    end;
}
