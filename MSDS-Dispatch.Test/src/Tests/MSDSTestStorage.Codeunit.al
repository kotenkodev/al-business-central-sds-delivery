namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using MsdsDispatch.Documents;
using MsdsDispatch.Setup;
using MsdsDispatch.Storage;
using System.TestLibraries.Utilities;
using System.Utilities;

codeunit 50559 "MSDS Test Storage"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure SaveFileStoresContent()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 content', TempBlob, InStr);

        MSDSDocumentMgt.SaveFile(MSDSDocument, 'test.pdf', InStr);

        MSDSDocument.Get(MSDSDocument."Entry No.");
        MSDSDocument.CalcFields("File Content");
        Assert.IsTrue(MSDSDocument."File Content".HasValue(), 'File Content should be stored in Blob.');
        Assert.AreEqual('test.pdf', MSDSDocument."File Name", 'File Name should be updated.');
    end;

    [Test]
    procedure SaveFileRejectsNonPdf()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        MSDSTestLibrary.BuildTextStream('not a pdf', TempBlob, InStr);

        asserterror MSDSDocumentMgt.SaveFile(MSDSDocument, 'notes.txt', InStr);

        Assert.ExpectedError('Only PDF files (.pdf) are allowed.');
    end;

    [Test]
    procedure SaveFileRejectsTooLargeFile()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        LargeText: Text;
        OutStr: OutStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 1);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);

        LargeText := PadStr('A', 1024 * 1024 + 100, 'A');
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(LargeText);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);

        asserterror MSDSDocumentMgt.SaveFile(MSDSDocument, 'huge.pdf', InStr);

        Assert.ExpectedError('File size exceeds the maximum allowed limit');
    end;

    [Test]
    procedure SaveFileUsesBlobStorage()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 hello', TempBlob, InStr);

        MSDSDocumentMgt.SaveFile(MSDSDocument, 'blob.pdf', InStr);

        MSDSDocument.Get(MSDSDocument."Entry No.");
        Assert.AreEqual(Enum::"MSDS Storage Type"::Blob, MSDSDocument."Storage Type", 'Document should record Blob storage type.');
    end;

    [Test]
    procedure LoadFileReturnsSameContent()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LoadedBlob: Codeunit "Temp Blob";
        SourceBlob: Codeunit "Temp Blob";
        InStr: InStream;
        LoadedText: Text;
        ReadInStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 Exact MSDS Payload 123', SourceBlob, InStr);

        MSDSDocumentMgt.SaveFile(MSDSDocument, 'payload.pdf', InStr);
        MSDSDocumentMgt.LoadFileToTempBlob(MSDSDocument, LoadedBlob);

        LoadedBlob.CreateInStream(ReadInStr, TextEncoding::UTF8);
        ReadInStr.ReadText(LoadedText);
        Assert.AreEqual('%PDF-1.4 Exact MSDS Payload 123', LoadedText, 'Loaded content must match saved content.');
    end;

    [Test]
    procedure ExternalStorageStubReturnsError()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::External, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 external test', TempBlob, InStr);

        asserterror MSDSDocumentMgt.SaveFile(MSDSDocument, 'ext.pdf', InStr);

        Assert.ExpectedError('External file storage is not implemented yet.');
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
    end;

    [Test]
    procedure SwitchingStorageTypeDoesNotBreakExistingBlobDocuments()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LoadedBlob: Codeunit "Temp Blob";
        SourceBlob: Codeunit "Temp Blob";
        InStr: InStream;
        LoadedText: Text;
        ReadInStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 Legacy Blob Data', SourceBlob, InStr);
        MSDSDocumentMgt.SaveFile(MSDSDocument, 'legacy.pdf', InStr);

        ConfigureStorage(Enum::"MSDS Storage Type"::External, 10);

        MSDSDocumentMgt.LoadFileToTempBlob(MSDSDocument, LoadedBlob);
        LoadedBlob.CreateInStream(ReadInStr, TextEncoding::UTF8);
        ReadInStr.ReadText(LoadedText);
        Assert.AreEqual('%PDF-1.4 Legacy Blob Data', LoadedText, 'Existing Blob document must still be readable after switching setup.');
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
    end;

    [Test]
    procedure ActivateRequiresFile()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);

        asserterror MSDSDocumentMgt.Activate(MSDSDocument);

        Assert.ExpectedError('Cannot activate an MSDS document without an attached PDF file.');
    end;

    [Test]
    procedure SaveFileRejectsEmptyFile()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        TempBlob.CreateInStream(InStr);

        asserterror MSDSDocumentMgt.SaveFile(MSDSDocument, 'empty.pdf', InStr);

        Assert.ExpectedError('Cannot upload an empty file.');
    end;

    [Test]
    procedure SaveFileRejectsFakePdfContent()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        MSDSTestLibrary.BuildTextStream('MZ fake executable', TempBlob, InStr);

        asserterror MSDSDocumentMgt.SaveFile(MSDSDocument, 'virus.pdf', InStr);

        Assert.ExpectedError('The uploaded file is not a valid PDF document.');
    end;

    local procedure ConfigureStorage(StorageType: Enum "MSDS Storage Type"; MaxFileSizeMB: Integer)
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        MSDSSetup."Storage Type" := StorageType;
        MSDSSetup."Max File Size (MB)" := MaxFileSizeMB;
        MSDSSetup.Modify();
    end;
}
