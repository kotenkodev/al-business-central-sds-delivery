namespace SdsDelivery.Test.Tests;

using Microsoft.Inventory.Item;
using SdsDelivery.Documents;
using SdsDelivery.Setup;
using System.TestLibraries.Utilities;
using System.Utilities;

codeunit 50551 "SDS Test Document"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";
        SDSLibrary: Codeunit "SDS Test Library";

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

    [Test]
    procedure ActivateSupersedesPreviousActive()
    var
        Item: Record Item;
        FirstDoc: Record "SDS Document";
        SecondDoc: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
    begin
        SDSLibrary.CreateItem(Item);
        SDSLibrary.CreateDocument(Item."No.", SDSLibrary.GetTestLanguageCode(), FirstDoc);
        SDSLibrary.CreateDocument(Item."No.", SDSLibrary.GetTestLanguageCode(), SecondDoc);

        SDSDocumentMgt.Activate(FirstDoc);
        SDSDocumentMgt.Activate(SecondDoc);

        FirstDoc.Get(FirstDoc."Entry No.");

        Assert.AreEqual(FirstDoc.Status::Superseded, FirstDoc.Status, '...');
    end;

    [Test]
    procedure OnlyOneActivePerItemAndLanguage()
    var
        Item: Record Item;
        LangA: Code[10];
        LangB: Code[10];
        DocA1: Record "SDS Document";
        DocA2: Record "SDS Document";
        DocA3: Record "SDS Document";
        DocB: Record "SDS Document";
        CheckDoc: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');
        LangB := SDSLibrary.GetTestLanguageCode('SDST2');


        SDSLibrary.CreateItem(Item);
        SDSLibrary.CreateDocument(Item."No.", LangA, DocA1);
        SDSLibrary.CreateDocument(Item."No.", LangA, DocA2);
        SDSLibrary.CreateDocument(Item."No.", LangA, DocA3);
        SDSLibrary.CreateDocument(Item."No.", LangB, DocB);

        SDSDocumentMgt.Activate(DocA1);
        SDSDocumentMgt.Activate(DocA2);
        SDSDocumentMgt.Activate(DocA3);
        SDSDocumentMgt.Activate(DocB);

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
        LangA: Code[10];
        DocA: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');
        SDSLibrary.CreateItem(Item);
        SDSLibrary.CreateDocument(Item."No.", LangA, DocA);

        DocA."Valid Until" := Today() - 1;
        DocA.Modify();
        Commit();

        asserterror SDSDocumentMgt.Activate(DocA);

        Assert.ExpectedError('Cannot activate an expired SDS document.');

        DocA.Get(DocA."Entry No.");

        Assert.AreEqual(DocA.Status::Draft, DocA.Status, 'Expired document should remain in Draft status.');
    end;

    [Test]
    procedure FindActiveFallsBackToDefaultLanguage()
    var
        Item: Record Item;
        LangA: Code[10];
        LangB: Code[10];
        DocA: Record "SDS Document";
        SDSSetup: Record "SDS Setup";
        FoundDoc: Record "SDS Document";
        IsFound: Boolean;
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        OldDefaultLanguage: Code[10];
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');
        LangB := SDSLibrary.GetTestLanguageCode('SDST2');

        SDSLibrary.CreateItem(Item);
        SDSLibrary.CreateDocument(Item."No.", LangA, DocA);

        SDSDocumentMgt.Activate(DocA);

        SDSSetup.GetSetup();

        OldDefaultLanguage := SDSSetup."Default Language Code";
        SDSSetup."Default Language Code" := LangA;
        SDSSetup.Modify();

        IsFound := SDSDocumentMgt.FindActiveDocument(Item."No.", LangB, FoundDoc);

        Assert.IsTrue(IsFound, 'Document should be found.');
        Assert.AreEqual(DocA."Entry No.", FoundDoc."Entry No.", 'Found document should be the same as the active one.');

        SDSSetup."Default Language Code" := OldDefaultLanguage;
        SDSSetup.Modify();
    end;

    [Test]
    procedure ExpiredDocumentIsNotFound()
    var
        Item: Record Item;
        LangA: Code[10];
        DocA: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        FoundDoc: Record "SDS Document";
        IsFound: Boolean;
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');

        SDSLibrary.CreateItem(Item);
        SDSLibrary.CreateDocument(Item."No.", LangA, DocA);

        DocA."Valid Until" := Today() - 1;
        DocA.Status := DocA.Status::Active;
        DocA.Modify();

        IsFound := SDSDocumentMgt.FindActiveDocument(Item."No.", LangA, FoundDoc);

        Assert.IsFalse(IsFound, 'Document should not be found.');
    end;

    [Test]
    procedure DocumentWithoutValidUntilNeverExpires()
    var
        Item: Record Item;
        DocA: Record "SDS Document";
        LangA: Code[10];
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        Expired: Boolean;
        ExpiredSoon: Boolean;
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');

        SDSLibrary.CreateItem(Item);
        SDSLibrary.CreateDocument(Item."No.", LangA, DocA);

        Expired := SDSDocumentMgt.IsExpired(DocA);
        ExpiredSoon := SDSDocumentMgt.IsExpiringSoon(DocA);

        Assert.IsFalse(Expired, 'Document without Valid Until should not be expired.');
        Assert.IsFalse(ExpiredSoon, 'Document without Valid Until should not be expiring soon.');
    end;

    [Test]
    procedure AutoVersionNumberingIncrementsPerItemAndLanguage()
    var
        Item: Record Item;
        Doc1: Record "SDS Document";
        Doc2: Record "SDS Document";
        DocOtherLang: Record "SDS Document";
        LangA: Code[10];
        LangB: Code[10];
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');
        LangB := SDSLibrary.GetTestLanguageCode('SDS2');
        SDSLibrary.CreateItem(Item);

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
        Doc1: Record "SDS Document";
        DocCustom: Record "SDS Document";
        LangA: Code[10];
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');
        SDSLibrary.CreateItem(Item);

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
        Doc: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangA: Code[10];
        LangB: Code[10];
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');
        LangB := SDSLibrary.GetTestLanguageCode('SDS2');
        SDSLibrary.CreateItem(Item);

        SDSLibrary.CreateDocument(Item."No.", LangA, Doc);
        SDSDocumentMgt.Activate(Doc);

        asserterror Doc.Validate("Language Code", LangB);
        Assert.ExpectedError('Draft');
    end;

    [Test]
    procedure CannotChangeItemOnActiveDocument()
    var
        Item1: Record Item;
        Item2: Record Item;
        Doc: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangA: Code[10];
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');
        SDSLibrary.CreateItem(Item1);
        SDSLibrary.CreateItem(Item2);

        SDSLibrary.CreateDocument(Item1."No.", LangA, Doc);
        SDSDocumentMgt.Activate(Doc);

        asserterror Doc.Validate("Item No.", Item2."No.");
        Assert.ExpectedError('Draft');
    end;

    [Test]
    procedure CannotChangeVersionOnActiveDocument()
    var
        Item: Record Item;
        Doc: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangA: Code[10];
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');
        SDSLibrary.CreateItem(Item);

        SDSLibrary.CreateDocument(Item."No.", LangA, Doc);
        SDSDocumentMgt.Activate(Doc);

        asserterror Doc.Validate("Version No.", 'V99');
        Assert.ExpectedError('Draft');
    end;

    [Test]
    procedure ModifyCannotCreateDuplicateActiveDocument()
    var
        Item: Record Item;
        Doc1: Record "SDS Document";
        Doc2: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangA: Code[10];
        LangB: Code[10];
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');
        LangB := SDSLibrary.GetTestLanguageCode('SDS2');
        SDSLibrary.CreateItem(Item);

        SDSLibrary.CreateDocument(Item."No.", LangA, Doc1);
        SDSDocumentMgt.Activate(Doc1);

        SDSLibrary.CreateDocument(Item."No.", LangB, Doc2);
        SDSDocumentMgt.Activate(Doc2);

        Doc2."Language Code" := LangA;
        asserterror Doc2.Modify(true);
        Assert.ExpectedError('Active');
    end;

    [Test]
    procedure CannotActivateDocumentWithoutLanguage()
    var
        Item: Record Item;
        Doc: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
    begin
        SDSLibrary.CreateItem(Item);

        Doc.Init();
        Doc.Validate("Item No.", Item."No.");
        Doc.Validate("Version No.", 'V1');
        Doc.Insert(true);

        SDSLibrary.BuildTextStream('%PDF-1.4 dummy', TempBlob, InStr);
        SDSDocumentMgt.SaveFile(Doc, 'dummy.pdf', InStr);

        asserterror SDSDocumentMgt.Activate(Doc);
        Assert.ExpectedError('Language Code');
    end;

    [Test]
    procedure CannotUploadFileToActiveDocument()
    var
        Item: Record Item;
        Doc: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        TempBlob: Codeunit "Temp Blob";
        InStr: InStream;
        LangA: Code[10];
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');
        SDSLibrary.CreateItem(Item);

        SDSLibrary.CreateDocument(Item."No.", LangA, Doc);
        SDSDocumentMgt.Activate(Doc);

        SDSLibrary.BuildTextStream('%PDF-1.4 updated', TempBlob, InStr);
        asserterror SDSDocumentMgt.SaveFile(Doc, 'updated.pdf', InStr);
        Assert.ExpectedError('Draft');
    end;
}
