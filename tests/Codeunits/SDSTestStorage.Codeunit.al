codeunit 50559 "SDS Test Storage"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure SaveFileStoresContent()
    begin
    end;

    [Test]
    procedure SaveFileRejectsNonPdf()
    begin
    end;

    [Test]
    procedure SaveFileRejectsTooLargeFile()
    begin
    end;

    [Test]
    procedure SaveFileUsesBlobStorage()
    begin
    end;

    [Test]
    procedure LoadFileReturnsSameContent()
    begin
    end;

    [Test]
    procedure ExternalStorageStubReturnsError()
    begin
    end;

    [Test]
    procedure SwitchingStorageTypeDoesNotBreakExistingBlobDocuments()
    begin
    end;

    [Test]
    procedure ActivateRequiresFile()
    begin
    end;
}
