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
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 content', TempBlob, InStr);

        MSDSDocumentMgt.SaveFile(SDSVersion, 'test.pdf', InStr);

        SDSVersion.Get(SDSVersion."Entry No.");
        SDSVersion.CalcFields("File Content");
        Assert.IsTrue(SDSVersion."File Content".HasValue(), 'File Content should be stored in Blob.');
        Assert.AreEqual('test.pdf', SDSVersion."File Name", 'File Name should be updated.');
    end;

    [Test]
    procedure SaveFileRejectsNonPdf()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        MSDSTestLibrary.BuildTextStream('not a pdf', TempBlob, InStr);

        asserterror MSDSDocumentMgt.SaveFile(SDSVersion, 'notes.txt', InStr);

        Assert.ExpectedError('Only PDF files (.pdf) are allowed.');
    end;

    [Test]
    procedure SaveFileRejectsTooLargeFile()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        LargeText: Text;
        OutStr: OutStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 1);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);

        LargeText := PadStr('A', 1024 * 1024 + 100, 'A');
        TempBlob.CreateOutStream(OutStr, TextEncoding::UTF8);
        OutStr.WriteText(LargeText);
        TempBlob.CreateInStream(InStr, TextEncoding::UTF8);

        asserterror MSDSDocumentMgt.SaveFile(SDSVersion, 'huge.pdf', InStr);

        Assert.ExpectedError('File size exceeds the maximum allowed limit');
    end;

    [Test]
    procedure SaveFileUsesBlobStorage()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 hello', TempBlob, InStr);

        MSDSDocumentMgt.SaveFile(SDSVersion, 'blob.pdf', InStr);

        SDSVersion.Get(SDSVersion."Entry No.");
        Assert.AreEqual(Enum::"MSDS Storage Type"::Blob, SDSVersion."Storage Type", 'Document should record Blob storage type.');
    end;

    [Test]
    procedure LoadFileReturnsSameContent()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LoadedBlob: Codeunit "Temp Blob";
        SourceBlob: Codeunit "Temp Blob";
        InStr: InStream;
        LoadedText: Text;
        ReadInStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 Exact MSDS Payload 123', SourceBlob, InStr);

        MSDSDocumentMgt.SaveFile(SDSVersion, 'payload.pdf', InStr);
        MSDSDocumentMgt.LoadFileToTempBlob(SDSVersion, LoadedBlob);

        LoadedBlob.CreateInStream(ReadInStr, TextEncoding::UTF8);
        ReadInStr.ReadText(LoadedText);
        Assert.AreEqual('%PDF-1.4 Exact MSDS Payload 123', LoadedText, 'Loaded content must match saved content.');
    end;

    [Test]
    procedure NewSetupStoresFilesWithoutAzureSettings()
    var
        Item: Record Item;
        MSDSSetup: Record "MSDS Setup";
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        MSDSSetup.DeleteAll();
        MSDSSetup.GetSetup();
        Assert.AreEqual(MSDSSetup."Storage Type"::Blob, MSDSSetup."Storage Type", 'Files must be stored in Business Central by default.');
        Assert.AreEqual('', MSDSSetup."Azure Blob Endpoint", 'A new setup must not point to a local emulator.');
        Assert.AreEqual('', MSDSSetup."Azure Storage Account", 'A new setup must have no Azure account.');
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 hello', TempBlob, InStr);

        MSDSDocumentMgt.SaveFile(SDSVersion, 'blob.pdf', InStr);
        MSDSDocumentMgt.Activate(SDSVersion);

        Clear(TempBlob);
        MSDSDocumentMgt.LoadFileToTempBlob(SDSVersion, TempBlob);
        Assert.IsTrue(TempBlob.HasValue(), 'The file must be readable without Azure settings.');
    end;

    [Test]
    procedure AzureStorageWithoutAccountIsRefused()
    var
        Item: Record Item;
        MSDSSetup: Record "MSDS Setup";
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::AzureBlob, 10);
        MSDSSetup.GetSetup();
        MSDSSetup."Azure Storage Account" := '';
        MSDSSetup.Modify();
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 hello', TempBlob, InStr);

        asserterror MSDSDocumentMgt.SaveFile(SDSVersion, 'blob.pdf', InStr);

        Assert.ExpectedError(MSDSSetup.FieldCaption("Azure Storage Account"));
    end;

    [Test]
    procedure ExternalStorageStubReturnsError()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::External, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 external test', TempBlob, InStr);

        asserterror MSDSDocumentMgt.SaveFile(SDSVersion, 'ext.pdf', InStr);

        Assert.ExpectedError('External file storage is not implemented yet.');
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
    end;

    [Test]
    procedure SwitchingStorageTypeDoesNotBreakExistingBlobDocuments()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LoadedBlob: Codeunit "Temp Blob";
        SourceBlob: Codeunit "Temp Blob";
        InStr: InStream;
        LoadedText: Text;
        ReadInStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        MSDSTestLibrary.BuildTextStream('%PDF-1.4 Legacy Blob Data', SourceBlob, InStr);
        MSDSDocumentMgt.SaveFile(SDSVersion, 'legacy.pdf', InStr);

        ConfigureStorage(Enum::"MSDS Storage Type"::External, 10);

        MSDSDocumentMgt.LoadFileToTempBlob(SDSVersion, LoadedBlob);
        LoadedBlob.CreateInStream(ReadInStr, TextEncoding::UTF8);
        ReadInStr.ReadText(LoadedText);
        Assert.AreEqual('%PDF-1.4 Legacy Blob Data', LoadedText, 'Existing Blob document must still be readable after switching setup.');
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
    end;

    [Test]
    procedure ActivateRequiresFile()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);

        asserterror MSDSDocumentMgt.Activate(SDSVersion);

        Assert.ExpectedError('Cannot activate an MSDS document without an attached PDF file.');
    end;

    [Test]
    procedure SaveFileRejectsEmptyFile()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        TempBlob.CreateInStream(InStr);

        asserterror MSDSDocumentMgt.SaveFile(SDSVersion, 'empty.pdf', InStr);

        Assert.ExpectedError('Cannot upload an empty file.');
    end;

    [Test]
    procedure SaveFileRejectsFakePdfContent()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        ConfigureStorage(Enum::"MSDS Storage Type"::Blob, 10);
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocumentWithoutFile(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        MSDSTestLibrary.BuildTextStream('MZ fake executable', TempBlob, InStr);

        asserterror MSDSDocumentMgt.SaveFile(SDSVersion, 'virus.pdf', InStr);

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
