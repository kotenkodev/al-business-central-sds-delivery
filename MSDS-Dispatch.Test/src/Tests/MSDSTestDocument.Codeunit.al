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
    procedure DocumentShowsWhoCreatedAndActivatedIt()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        MSDSDocumentCard: TestPage "MSDS Document Card";
        BeforeActivation: DateTime;
    begin
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        Assert.AreEqual('', MSDSDocument."Activated By", 'A draft has no activating user.');
        Assert.AreEqual(0DT, MSDSDocument."Activated At", 'A draft has no activation time.');

        BeforeActivation := CurrentDateTime();
        MSDSDocumentMgt.Activate(MSDSDocument);

        MSDSDocument.Get(MSDSDocument."Entry No.");
        MSDSDocument.CalcFields("Created By");
        Assert.AreEqual(UserId(), MSDSDocument."Created By", 'Created By must be the current user.');
        Assert.AreEqual(UserId(), MSDSDocument."Activated By", 'Activated By must be the current user.');
        Assert.IsTrue(MSDSDocument."Activated At" >= BeforeActivation - 1000, 'Activated At must be the time of activation.');

        MSDSDocumentCard.OpenView();
        MSDSDocumentCard.GoToRecord(MSDSDocument);
        MSDSDocumentCard."Created By".AssertEquals(MSDSDocument."Created By");
        MSDSDocumentCard."Activated By".AssertEquals(MSDSDocument."Activated By");
    end;

    [Test]
    procedure SupersededDocumentKeepsItsActivation()
    var
        Item: Record Item;
        OldDocument: Record "MSDS Document";
        NewDocument: Record "MSDS Document";
        ActivatedAt: DateTime;
    begin
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', OldDocument);
        OldDocument.Get(OldDocument."Entry No.");
        ActivatedAt := OldDocument."Activated At";

        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V2', NewDocument);

        OldDocument.Get(OldDocument."Entry No.");
        Assert.AreEqual(OldDocument.Status::Superseded, OldDocument.Status, 'The old version must be Superseded.');
        Assert.AreEqual(UserId(), OldDocument."Activated By", 'The old version must keep the user who activated it.');
        Assert.AreEqual(ActivatedAt, OldDocument."Activated At", 'The old version must keep its activation time.');
    end;

    [Test]
    procedure ListHidesSupersededVersionsAndCardShowsThem()
    var
        Item: Record Item;
        OldDocument: Record "MSDS Document";
        ActiveDocument: Record "MSDS Document";
        DraftDocument: Record "MSDS Document";
        MSDSDocumentList: TestPage "MSDS Document List";
        MSDSDocumentCard: TestPage "MSDS Document Card";
        LanguageCode: Code[10];
    begin
        MSDSTestLibrary.CreateItem(Item);
        LanguageCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LanguageCode, 'V1', OldDocument);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LanguageCode, 'V2', ActiveDocument);
        MSDSTestLibrary.CreateDocument(Item."No.", LanguageCode, DraftDocument);

        MSDSDocumentList.OpenView();
        Assert.IsFalse(MSDSDocumentList.GoToRecord(OldDocument), 'The list must hide the superseded version.');
        Assert.IsTrue(MSDSDocumentList.GoToRecord(ActiveDocument), 'The list must show the active version.');
        Assert.IsTrue(MSDSDocumentList.GoToRecord(DraftDocument), 'The list must show the draft.');

        MSDSDocumentCard.OpenView();
        MSDSDocumentCard.GoToRecord(ActiveDocument);
        Assert.IsTrue(MSDSDocumentCard.PreviousVersions.First(), 'The card must list the previous version.');
        MSDSDocumentCard.PreviousVersions."Version No.".AssertEquals('V1');
        Assert.IsFalse(MSDSDocumentCard.PreviousVersions.Next(), 'The card must list only superseded versions.');
    end;

    [Test]
    procedure ListKeepsStatusFilterOfCaller()
    var
        Item: Record Item;
        OldDocument: Record "MSDS Document";
        ActiveDocument: Record "MSDS Document";
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentList: TestPage "MSDS Document List";
    begin
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', OldDocument);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V2', ActiveDocument);

        MSDSDocument.SetRange(Status, MSDSDocument.Status::Superseded);
        MSDSDocumentList.Trap();
        Page.Run(Page::"MSDS Document List", MSDSDocument);

        Assert.IsTrue(MSDSDocumentList.GoToRecord(OldDocument), 'The status filter of the caller must stay.');
        Assert.IsFalse(MSDSDocumentList.GoToRecord(ActiveDocument), 'The status filter of the caller must stay.');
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
    procedure FindActiveDoesNotFallBackToOtherLanguage()
    var
        Item: Record Item;
        DocA: Record "MSDS Document";
        FoundDoc: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        LangA: Code[10];
        LangB: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();
        LangB := MSDSTestLibrary.GetTestLanguageCode('MSDST2');

        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangA, 'V1', DocA);

        Assert.IsTrue(MSDSDocumentMgt.FindActiveDocument(Item."No.", LangA, FoundDoc), 'Document in its own language should be found.');
        Assert.IsFalse(MSDSDocumentMgt.FindActiveDocument(Item."No.", LangB, FoundDoc), 'Document in another language must not be used.');
        Assert.IsFalse(MSDSDocumentMgt.FindActiveDocument(Item."No.", '', FoundDoc), 'Blank language must find nothing.');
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
