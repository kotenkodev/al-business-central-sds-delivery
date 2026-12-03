namespace SdsDelivery.Test.Tests;

using Microsoft.Inventory.Item;
using SdsDelivery.Documents;
using SdsDelivery.Setup;
using SdsDelivery.Storage;
using System.TestLibraries.Utilities;
using System.Utilities;

codeunit 50559 "SDS Test Storage"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure SaveFileStoresContent()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"SDS Storage Type"::Blob, 10);
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        SDSTestLibrary.BuildTextStream('%PDF-1.4 content', TempBlob, InStr);

        SDSDocumentMgt.SaveFile(SDSDocument, 'test.pdf', InStr);

        SDSDocument.Get(SDSDocument."Entry No.");
        SDSDocument.CalcFields("File Content");
        Assert.IsTrue(SDSDocument."File Content".HasValue(), 'File Content should be stored in Blob.');
        Assert.AreEqual('test.pdf', SDSDocument."File Name", 'File Name should be updated.');
    end;

    [Test]
    procedure SaveFileRejectsNonPdf()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"SDS Storage Type"::Blob, 10);
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        SDSTestLibrary.BuildTextStream('not a pdf', TempBlob, InStr);

        asserterror SDSDocumentMgt.SaveFile(SDSDocument, 'notes.txt', InStr);

        Assert.ExpectedError('Only PDF files (.pdf) are allowed.');
    end;

    [Test]
    procedure SaveFileRejectsTooLargeFile()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        LargeText: Text;
        OutStr: OutStream;
    begin
        ConfigureStorage(Enum::"SDS Storage Type"::Blob, 1);
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);

        LargeText := PadStr('A', 1024 * 1024 + 100, 'A');
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(LargeText);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);

        asserterror SDSDocumentMgt.SaveFile(SDSDocument, 'huge.pdf', InStr);

        Assert.ExpectedError('File size exceeds the maximum allowed limit');
    end;

    [Test]
    procedure SaveFileUsesBlobStorage()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"SDS Storage Type"::Blob, 10);
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        SDSTestLibrary.BuildTextStream('%PDF-1.4 hello', TempBlob, InStr);

        SDSDocumentMgt.SaveFile(SDSDocument, 'blob.pdf', InStr);

        SDSDocument.Get(SDSDocument."Entry No.");
        Assert.AreEqual(Enum::"SDS Storage Type"::Blob, SDSDocument."Storage Type", 'Document should record Blob storage type.');
    end;

    [Test]
    procedure LoadFileReturnsSameContent()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LoadedBlob: Codeunit "Temp Blob";
        SourceBlob: Codeunit "Temp Blob";
        InStr: InStream;
        LoadedText: Text;
        ReadInStr: InStream;
    begin
        ConfigureStorage(Enum::"SDS Storage Type"::Blob, 10);
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        SDSTestLibrary.BuildTextStream('%PDF-1.4 Exact SDS Payload 123', SourceBlob, InStr);

        SDSDocumentMgt.SaveFile(SDSDocument, 'payload.pdf', InStr);
        SDSDocumentMgt.LoadFileToTempBlob(SDSDocument, LoadedBlob);

        LoadedBlob.CreateInStream(ReadInStr, TextEncoding::UTF8);
        ReadInStr.ReadText(LoadedText);
        Assert.AreEqual('%PDF-1.4 Exact SDS Payload 123', LoadedText, 'Loaded content must match saved content.');
    end;

    [Test]
    procedure ExternalStorageStubReturnsError()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"SDS Storage Type"::External, 10);
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        SDSTestLibrary.BuildTextStream('%PDF-1.4 external test', TempBlob, InStr);

        asserterror SDSDocumentMgt.SaveFile(SDSDocument, 'ext.pdf', InStr);

        Assert.ExpectedError('External file storage is not implemented yet.');
        ConfigureStorage(Enum::"SDS Storage Type"::Blob, 10);
    end;

    [Test]
    procedure SwitchingStorageTypeDoesNotBreakExistingBlobDocuments()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LoadedBlob: Codeunit "Temp Blob";
        SourceBlob: Codeunit "Temp Blob";
        InStr: InStream;
        LoadedText: Text;
        ReadInStr: InStream;
    begin
        ConfigureStorage(Enum::"SDS Storage Type"::Blob, 10);
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        SDSTestLibrary.BuildTextStream('%PDF-1.4 Legacy Blob Data', SourceBlob, InStr);
        SDSDocumentMgt.SaveFile(SDSDocument, 'legacy.pdf', InStr);

        ConfigureStorage(Enum::"SDS Storage Type"::External, 10);

        SDSDocumentMgt.LoadFileToTempBlob(SDSDocument, LoadedBlob);
        LoadedBlob.CreateInStream(ReadInStr, TextEncoding::UTF8);
        ReadInStr.ReadText(LoadedText);
        Assert.AreEqual('%PDF-1.4 Legacy Blob Data', LoadedText, 'Existing Blob document must still be readable after switching setup.');
        ConfigureStorage(Enum::"SDS Storage Type"::Blob, 10);
    end;

    [Test]
    procedure ActivateRequiresFile()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
    begin
        ConfigureStorage(Enum::"SDS Storage Type"::Blob, 10);
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);

        asserterror SDSDocumentMgt.Activate(SDSDocument);

        Assert.ExpectedError('Cannot activate an SDS document without an attached PDF file.');
    end;

    [Test]
    procedure SaveFileRejectsEmptyFile()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"SDS Storage Type"::Blob, 10);
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        TempBlob.CreateInStream(InStr);

        asserterror SDSDocumentMgt.SaveFile(SDSDocument, 'empty.pdf', InStr);

        Assert.ExpectedError('Cannot upload an empty file.');
    end;

    [Test]
    procedure SaveFileRejectsFakePdfContent()
    var
        Item: Record Item;
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"SDS Storage Type"::Blob, 10);
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocumentWithoutFile(Item."No.", SDSTestLibrary.GetTestLanguageCode(), SDSDocument);
        SDSTestLibrary.BuildTextStream('MZ fake executable', TempBlob, InStr);

        asserterror SDSDocumentMgt.SaveFile(SDSDocument, 'virus.pdf', InStr);

        Assert.ExpectedError('The uploaded file is not a valid PDF document.');
    end;

    local procedure ConfigureStorage(StorageType: Enum "SDS Storage Type"; MaxFileSizeMB: Integer)
    var
        SDSSetup: Record "SDS Setup";
    begin
        SDSSetup.GetSetup();
        SDSSetup."Storage Type" := StorageType;
        SDSSetup."Max File Size (MB)" := MaxFileSizeMB;
        SDSSetup.Modify();
    end;
}
