codeunit 50551 "SDS Test Document"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure GetSetupTwiceCreatesOneRecord()
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.DeleteAll();

        SDSSetup.GetSetup();
        SDSSetup.GetSetup();

        Assert.RecordCount(SDSSetup, 1);
    end;

    [Test]
    procedure UnknownItemIsRejected()
    var
        SDSDocument: Record "SDS Document";
    begin
        SDSDocument.Init();

        asserterror SDSDocument.Validate("Item No.", 'NO-SUCH-ITEM');

        Assert.ExpectedError('NO-SUCH-ITEM');
    end;

    [Test]
    procedure FutureRevisionDateIsRejected()
    var
        SDSDocument: Record "SDS Document";
    begin
        SDSDocument.Init();

        asserterror SDSDocument.Validate("Revision Date", Today() + 1);

        Assert.ExpectedError('Revision Date cannot be in the future.');
    end;

    [Test]
    procedure ValidUntilBeforeRevisionDateIsRejected()
    var
        SDSDocument: Record "SDS Document";
    begin
        SDSDocument.Init();
        SDSDocument.Validate("Revision Date", Today() - 10);

        asserterror SDSDocument.Validate("Valid Until", Today() - 20);

        Assert.ExpectedError('Valid Until date cannot be before the Revision Date.');
    end;

    [Test]
    procedure NewDocumentStartsAsDraft()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
    begin
        SDSTestLibrary.CreateItem(Item);

        SDSTestLibrary.CreateDocument(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);

        Assert.AreEqual(SDSDocument.Status::Draft, SDSDocument.Status, 'New document must be Draft.');
    end;

    [Test]
    procedure OnlyDraftCanBeDeleted()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
    begin
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocument(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        SDSDocument.Status := SDSDocument.Status::Active;
        SDSDocument.Modify();

        asserterror SDSDocument.Delete(true);

        Assert.ExpectedError('Only documents in Draft status can be deleted.');
    end;
}
