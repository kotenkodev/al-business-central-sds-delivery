namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;
using System.Utilities;

codeunit 50584 "MSDS Test Add File"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";
        ConfirmReply: Boolean;
        DialogActivate: Boolean;
        DialogLanguageCode: Code[10];
        DialogRevisionDate: Date;
        PdfTok: Label '%PDF-1.4 dummy', Locked = true;

    [Test]
    [HandlerFunctions('AddFileHandler')]
    procedure FileBecomesActiveVersionInOneStep()
    var
        SDSVersion: Record "MSDS SDS Version";
        SDSNo: Code[20];
    begin
        SDSNo := MSDSTestLibrary.CreateSDS();
        SetDialogValues(Today(), true);

        AddFileToSDS(SDSNo);

        FindOnlyVersion(SDSNo, SDSVersion);
        Assert.AreEqual(SDSVersion.Status::Active, SDSVersion.Status, 'The version must be active without a second step.');
        Assert.AreEqual('V1', SDSVersion."Version No.", 'The version no. must be filled in.');
        Assert.AreEqual(DialogLanguageCode, SDSVersion."Language Code", 'The version must have the language of the dialog.');
        Assert.AreEqual(Today(), SDSVersion."Revision Date", 'The version must have the date of the dialog.');
        Assert.AreEqual('sheet.pdf', SDSVersion."File Name", 'The version must have the file.');
    end;

    [Test]
    [HandlerFunctions('AddFileHandler')]
    procedure DraftIsSavedWhenActivateIsOff()
    var
        SDSVersion: Record "MSDS SDS Version";
        SDSNo: Code[20];
    begin
        SDSNo := MSDSTestLibrary.CreateSDS();
        SetDialogValues(Today(), false);

        AddFileToSDS(SDSNo);

        FindOnlyVersion(SDSNo, SDSVersion);
        Assert.AreEqual(SDSVersion.Status::Draft, SDSVersion.Status, 'The version must stay a draft.');
    end;

    [Test]
    [HandlerFunctions('AddFileHandler')]
    procedure FileForItemCreatesLinkedSDS()
    var
        Item: Record Item;
        SDS: Record "MSDS SDS";
        SDSVersion: Record "MSDS SDS Version";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        AddFileDialog: Page "MSDS Add File Dialog";
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        SetDialogValues(Today(), true);
        AddFileDialog.SetNewSDSForItem(Item."No.", 'UV ink yellow');
        SetPdf(AddFileDialog);

        MSDSDocumentMgt.RunAddFileDialog(AddFileDialog);

        SDS.Get(MSDSTestLibrary.GetItemSDSNo(Item."No."));
        Assert.AreEqual('UV ink yellow', SDS.Name, 'The SDS must have the name of the dialog.');
        FindOnlyVersion(SDS."No.", SDSVersion);
        Assert.AreEqual(SDSVersion.Status::Active, SDSVersion.Status, 'The first version must be active.');
    end;

    [Test]
    [HandlerFunctions('AddFileHandler,ConfirmHandler')]
    procedure VersionStaysDraftWhenUserAnswersNo()
    var
        Item: Record Item;
        Customer: Record Customer;
        SDSVersion: Record "MSDS SDS Version";
        SDSNo: Code[20];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        SetDialogValues(Today(), true);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(DialogLanguageCode));
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", DialogLanguageCode, 'V1', SDSVersion);
        SDSNo := SDSVersion."SDS No.";
        ConfirmReply := false;

        AddFileToSDS(SDSNo);

        SDSVersion.Get(SDSVersion."Entry No.");
        Assert.AreEqual(SDSVersion.Status::Active, SDSVersion.Status, 'The old version must stay active.');
        SDSVersion.SetRange("SDS No.", SDSNo);
        SDSVersion.SetRange(Status, SDSVersion.Status::Draft);
        Assert.AreEqual(1, SDSVersion.Count(), 'The new version must be kept as a draft.');
    end;

    [Test]
    [HandlerFunctions('AddFileHandler')]
    procedure MissingLanguageSavesNothing()
    var
        SDSNo: Code[20];
    begin
        SDSNo := MSDSTestLibrary.CreateSDS();
        Commit();
        SetDialogValues(Today(), true);
        DialogLanguageCode := '';

        asserterror AddFileToSDS(SDSNo);

        Assert.ExpectedError('Choose the language of the PDF.');
        AssertNoVersions(SDSNo);
    end;

    [Test]
    [HandlerFunctions('AddFileHandler')]
    procedure MissingRevisionDateSavesNothing()
    var
        SDSNo: Code[20];
    begin
        SDSNo := MSDSTestLibrary.CreateSDS();
        SetDialogValues(0D, true);
        Commit();

        asserterror AddFileToSDS(SDSNo);

        Assert.ExpectedError('Enter the revision date');
        AssertNoVersions(SDSNo);
    end;

    [Test]
    [HandlerFunctions('AddFileHandler')]
    procedure MissingFileCreatesNoSDSForItem()
    var
        Item: Record Item;
        ItemSDS: Record "MSDS Item SDS";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        AddFileDialog: Page "MSDS Add File Dialog";
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        SetDialogValues(Today(), true);
        Commit();
        AddFileDialog.SetNewSDSForItem(Item."No.", 'UV ink yellow');

        asserterror MSDSDocumentMgt.RunAddFileDialog(AddFileDialog);

        Assert.ExpectedError('Choose a PDF file.');
        ItemSDS.SetRange("Item No.", Item."No.");
        Assert.IsTrue(ItemSDS.IsEmpty(), 'No SDS must be created without a file.');
    end;

    [Test]
    procedure FileThatIsNotPdfIsRefused()
    var
        TempBlob: Codeunit "Temp Blob";
        AddFileDialog: Page "MSDS Add File Dialog";
        InStr: InStream;
    begin
        MSDSTestLibrary.ResetSetupToDefaults();
        MSDSTestLibrary.BuildTextStream('plain text', TempBlob, InStr);

        asserterror AddFileDialog.SetFile('sheet.pdf', InStr);

        Assert.ExpectedError('not a valid PDF');
    end;

    local procedure SetDialogValues(RevisionDate: Date; ActivateVersion: Boolean)
    begin
        MSDSTestLibrary.ResetSetupToDefaults();
        DialogLanguageCode := MSDSTestLibrary.GetTestLanguageCode();
        DialogRevisionDate := RevisionDate;
        DialogActivate := ActivateVersion;
    end;

    local procedure AddFileToSDS(SDSNo: Code[20])
    var
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        AddFileDialog: Page "MSDS Add File Dialog";
    begin
        AddFileDialog.SetSDS(SDSNo, '');
        SetPdf(AddFileDialog);
        MSDSDocumentMgt.RunAddFileDialog(AddFileDialog);
    end;

    local procedure SetPdf(var AddFileDialog: Page "MSDS Add File Dialog")
    var
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        MSDSTestLibrary.BuildTextStream(PdfTok, TempBlob, InStr);
        AddFileDialog.SetFile('sheet.pdf', InStr);
        // The dialog is modal and cannot open inside the write transaction of the test data.
        Commit();
    end;

    local procedure FindOnlyVersion(SDSNo: Code[20]; var SDSVersion: Record "MSDS SDS Version")
    begin
        SDSVersion.SetRange("SDS No.", SDSNo);
        Assert.AreEqual(1, SDSVersion.Count(), 'The SDS must have one version.');
        SDSVersion.FindFirst();
    end;

    local procedure AssertNoVersions(SDSNo: Code[20])
    var
        SDSVersion: Record "MSDS SDS Version";
    begin
        SDSVersion.SetRange("SDS No.", SDSNo);
        Assert.IsTrue(SDSVersion.IsEmpty(), 'Nothing must be saved after an error.');
    end;

    [ModalPageHandler]
    procedure AddFileHandler(var AddFileDialog: TestPage "MSDS Add File Dialog")
    begin
        if DialogLanguageCode <> '' then
            AddFileDialog.LanguageCodeField.SetValue(DialogLanguageCode);
        if DialogRevisionDate <> 0D then
            AddFileDialog.RevisionDateField.SetValue(DialogRevisionDate);
        AddFileDialog.ActivateField.SetValue(DialogActivate);
        AddFileDialog.OK().Invoke();
    end;

    [ConfirmHandler]
    procedure ConfirmHandler(Question: Text[1024]; var Reply: Boolean)
    begin
        Reply := ConfirmReply;
    end;
}
