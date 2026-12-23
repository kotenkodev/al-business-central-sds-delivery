namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using MsdsDispatch.Documents;
using MsdsDispatch.Setup;
using System.TestLibraries.Utilities;
using System.Utilities;

codeunit 50551 "MSDS Test Document"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure GetSetupTwiceCreatesOneRecord()
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.DeleteAll();

        MSDSSetup.GetSetup();
        MSDSSetup.GetSetup();

        Assert.RecordCount(MSDSSetup, 1);
    end;

    [Test]
    procedure UnknownItemIsRejected()
    var
        MSDSDocument: Record "MSDS Document";
    begin
        MSDSDocument.Init();

        asserterror MSDSDocument.Validate("Item No.", 'NO-SUCH-ITEM');

        Assert.ExpectedError('NO-SUCH-ITEM');
    end;

    [Test]
    procedure FutureRevisionDateIsRejected()
    var
        MSDSDocument: Record "MSDS Document";
    begin
        MSDSDocument.Init();

        asserterror MSDSDocument.Validate("Revision Date", Today() + 1);

        Assert.ExpectedError('Revision Date cannot be in the future.');
    end;

    [Test]
    procedure ValidUntilBeforeRevisionDateIsRejected()
    var
        MSDSDocument: Record "MSDS Document";
    begin
        MSDSDocument.Init();
        MSDSDocument.Validate("Revision Date", Today() - 10);

        asserterror MSDSDocument.Validate("Valid Until", Today() - 20);

        Assert.ExpectedError('Valid Until date cannot be before the Revision Date.');
    end;

    [Test]
    procedure NewDocumentStartsAsDraft()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
    begin
        MSDSTestLibrary.CreateItem(Item);

        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);

        Assert.AreEqual(MSDSDocument.Status::Draft, MSDSDocument.Status, 'New document must be Draft.');
    end;

    [Test]
    procedure OnlyDraftCanBeDeleted()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
    begin
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        MSDSDocument.Status := MSDSDocument.Status::Active;
        MSDSDocument.Modify();

        asserterror MSDSDocument.Delete(true);

        Assert.ExpectedError('Only documents in Draft status can be deleted.');
    end;

    [Test]
    procedure ActivateSupersedesPreviousActive()
    var
        Item: Record Item;
        FirstDoc: Record "MSDS Document";
        SecondDoc: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), FirstDoc);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SecondDoc);

        MSDSDocumentMgt.Activate(FirstDoc);
        MSDSDocumentMgt.Activate(SecondDoc);

        FirstDoc.Get(FirstDoc."Entry No.");

        Assert.AreEqual(FirstDoc.Status::Superseded, FirstDoc.Status, 'Activating a new version must supersede the previous active document.');
    end;

    [Test]
    procedure OnlyOneActivePerItemAndLanguage()
    var
        Item: Record Item;
        DocA1: Record "MSDS Document";
        DocA2: Record "MSDS Document";
        DocA3: Record "MSDS Document";
        DocB: Record "MSDS Document";
        CheckDoc: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LangA: Code[10];
        LangB: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDST2');

        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocument(Item."No.", LangA, DocA1);
        MSDSTestLibrary.CreateDocument(Item."No.", LangA, DocA2);
        MSDSTestLibrary.CreateDocument(Item."No.", LangA, DocA3);
        MSDSTestLibrary.CreateDocument(Item."No.", LangB, DocB);

        MSDSDocumentMgt.Activate(DocA1);
        MSDSDocumentMgt.Activate(DocA2);
        MSDSDocumentMgt.Activate(DocA3);
        MSDSDocumentMgt.Activate(DocB);

        CheckDoc.SetRange("Item No.", Item."No.");
        CheckDoc.SetRange("Language Code", LangA);
        CheckDoc.SetRange("Status", CheckDoc.Status::Active);
        Assert.RecordCount(CheckDoc, 1);

        CheckDoc.Reset();

        CheckDoc.SetRange("Item No.", Item."No.");
        CheckDoc.SetRange("Language Code", LangB);
        CheckDoc.SetRange("Status", CheckDoc.Status::Active);
        Assert.RecordCount(CheckDoc, 1);
    end;

    [Test]
    procedure ActivateRejectsExpiredDocument()
    var
        Item: Record Item;
        DocA: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LangA: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocument(Item."No.", LangA, DocA);

        DocA."Valid Until" := Today() - 1;
        DocA.Modify();
        Commit();

        asserterror MSDSDocumentMgt.Activate(DocA);

        Assert.ExpectedError('Cannot activate an expired MSDS document.');

        DocA.Get(DocA."Entry No.");

        Assert.AreEqual(DocA.Status::Draft, DocA.Status, 'Expired document should remain in Draft status.');
    end;

    [Test]
    procedure FindActiveFallsBackToDefaultLanguage()
    var
        Item: Record Item;
        DocA: Record "MSDS Document";
        MSDSSetup: Record "MSDS Setup";
        FoundDoc: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LangA: Code[10];
        LangB: Code[10];
        IsFound: Boolean;
        OldDefaultLanguage: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDST2');

        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocument(Item."No.", LangA, DocA);

        MSDSDocumentMgt.Activate(DocA);

        MSDSSetup.GetSetup();

        OldDefaultLanguage := MSDSSetup."Default Language Code";
        MSDSSetup."Default Language Code" := LangA;
        MSDSSetup.Modify();

        IsFound := MSDSDocumentMgt.FindActiveDocument(Item."No.", LangB, FoundDoc);

        Assert.IsTrue(IsFound, 'Document should be found.');
        Assert.AreEqual(DocA."Entry No.", FoundDoc."Entry No.", 'Found document should be the same as the active one.');

        MSDSSetup."Default Language Code" := OldDefaultLanguage;
        MSDSSetup.Modify();
    end;

    [Test]
    procedure ExpiredDocumentIsNotFound()
    var
        Item: Record Item;
        DocA: Record "MSDS Document";
        FoundDoc: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LangA: Code[10];
        IsFound: Boolean;
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();

        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocument(Item."No.", LangA, DocA);

        DocA."Valid Until" := Today() - 1;
        DocA.Status := DocA.Status::Active;
        DocA.Modify();

        IsFound := MSDSDocumentMgt.FindActiveDocument(Item."No.", LangA, FoundDoc);

        Assert.IsFalse(IsFound, 'Document should not be found.');
    end;

    [Test]
    procedure DocumentWithoutValidUntilNeverExpires()
    var
        Item: Record Item;
        DocA: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LangA: Code[10];
        Expired: Boolean;
        ExpiredSoon: Boolean;
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();

        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocument(Item."No.", LangA, DocA);

        Expired := MSDSDocumentMgt.IsExpired(DocA);
        ExpiredSoon := MSDSDocumentMgt.IsExpiringSoon(DocA);

        Assert.IsFalse(Expired, 'Document without Valid Until should not be expired.');
        Assert.IsFalse(ExpiredSoon, 'Document without Valid Until should not be expiring soon.');
    end;

    [Test]
    procedure AutoVersionNumberingIncrementsPerItemAndLanguage()
    var
        Item: Record Item;
        Doc1: Record "MSDS Document";
        Doc2: Record "MSDS Document";
        DocOtherLang: Record "MSDS Document";
        LangA: Code[10];
        LangB: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDS2');
        MSDSTestLibrary.CreateItem(Item);

        Doc1.Init();
        Doc1.Validate("Item No.", Item."No.");
        Doc1.Validate("Language Code", LangA);
        Doc1.Insert(true);
        Assert.AreEqual('V1', Doc1."Version No.", 'First document for item/language should be V1.');

        Doc2.Init();
        Doc2.Validate("Item No.", Item."No.");
        Doc2.Validate("Language Code", LangA);
        Doc2.Insert(true);
        Assert.AreEqual('V2', Doc2."Version No.", 'Second document for same item/language should be V2.');

        DocOtherLang.Init();
        DocOtherLang.Validate("Item No.", Item."No.");
        DocOtherLang.Validate("Language Code", LangB);
        DocOtherLang.Insert(true);
        Assert.AreEqual('V1', DocOtherLang."Version No.", 'First document for another language should start at V1.');
    end;

    [Test]
    procedure ManualVersionNoIsPreserved()
    var
        Item: Record Item;
        Doc1: Record "MSDS Document";
        DocCustom: Record "MSDS Document";
        LangA: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateItem(Item);

        Doc1.Init();
        Doc1.Validate("Item No.", Item."No.");
        Doc1.Validate("Language Code", LangA);
        Doc1.Insert(true);

        DocCustom.Init();
        DocCustom.Validate("Item No.", Item."No.");
        DocCustom.Validate("Version No.", '2.5');
        DocCustom.Validate("Language Code", LangA);
        DocCustom.Insert(true);

        Assert.AreEqual('2.5', DocCustom."Version No.", 'Manually specified Version No. must not be overwritten.');
    end;

    [Test]
    procedure CannotChangeLanguageOnActiveDocument()
    var
        Item: Record Item;
        Doc: Record "MSDS Document";
        LangA: Code[10];
        LangB: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDS2');
        MSDSTestLibrary.CreateItem(Item);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', Doc);

        asserterror Doc.Validate("Language Code", LangB);
        Assert.ExpectedError('Draft');
    end;

    [Test]
    procedure CannotChangeItemOnActiveDocument()
    var
        Item1: Record Item;
        Item2: Record Item;
        Doc: Record "MSDS Document";
        LangA: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateItem(Item1);
        MSDSTestLibrary.CreateItem(Item2);

        MSDSTestLibrary.CreateActiveDocument(Item1."No.", LangA, 'V1', Doc);

        asserterror Doc.Validate("Item No.", Item2."No.");
        Assert.ExpectedError('Draft');
    end;

    [Test]
    procedure CannotChangeVersionOnActiveDocument()
    var
        Item: Record Item;
        Doc: Record "MSDS Document";
        LangA: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateItem(Item);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', Doc);

        asserterror Doc.Validate("Version No.", 'V99');
        Assert.ExpectedError('Draft');
    end;

    [Test]
    procedure ModifyCannotCreateDuplicateActiveDocument()
    var
        Item: Record Item;
        Doc1: Record "MSDS Document";
        Doc2: Record "MSDS Document";
        LangA: Code[10];
        LangB: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDS2');
        MSDSTestLibrary.CreateItem(Item);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', Doc1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangB, 'V1', Doc2);

        Doc2."Language Code" := LangA;
        asserterror Doc2.Modify(true);
        Assert.ExpectedError('Active');
    end;

    [Test]
    procedure CannotActivateDocumentWithoutLanguage()
    var
        Item: Record Item;
        Doc: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        MSDSTestLibrary.CreateItem(Item);

        Doc.Init();
        Doc.Validate("Item No.", Item."No.");
        Doc.Validate("Version No.", 'V1');
        Doc.Insert(true);

        MSDSTestLibrary.BuildTextStream('%PDF-1.4 dummy', TempBlob, InStr);
        MSDSDocumentMgt.SaveFile(Doc, 'dummy.pdf', InStr);

        asserterror MSDSDocumentMgt.Activate(Doc);
        Assert.ExpectedError('Language Code');
    end;

    [Test]
    procedure CannotUploadFileToActiveDocument()
    var
        Item: Record Item;
        Doc: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        LangA: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateItem(Item);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', Doc);

        MSDSTestLibrary.BuildTextStream('%PDF-1.4 updated', TempBlob, InStr);
        asserterror MSDSDocumentMgt.SaveFile(Doc, 'updated.pdf', InStr);
        Assert.ExpectedError('Draft');
    end;
}
