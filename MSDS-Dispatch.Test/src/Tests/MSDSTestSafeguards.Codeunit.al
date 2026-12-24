namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50572 "MSDS Test Safeguards"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure ItemThatIsNotInvoicedIsLeftOut()
    var
        InvoicedItem: Record Item;
        NotInvoicedItem: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        SalesInvoiceLine: Record "Sales Invoice Line";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 2, InvoicedItem, SDSVersion);
        MSDSTestLibrary.CreateMSDSItem(NotInvoicedItem, true);
        SalesInvoiceLine.Get(InvNo, 20000);
        SalesInvoiceLine."No." := NotInvoicedItem."No.";
        SalesInvoiceLine.Quantity := 0;
        SalesInvoiceLine.Modify();

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(InvoicedItem."No.", MSDSDispatchLine."Item No.", 'Only the invoiced item must be listed.');
    end;

    [Test]
    procedure InvoiceWithOnlyZeroLinesCreatesNoDispatch()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        MSDSDispatch: Record "MSDS Dispatch";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSVersion);
        SetInvoiceQuantity(InvNo, 0);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure CustomerWithOnlyZeroLineGetsNoUpdate()
    var
        Item: Record Item;
        Customer: Record Customer;
        OldDocument: Record "MSDS SDS Version";
        NewDocument: Record "MSDS SDS Version";
        MSDSDispatch: Record "MSDS Dispatch";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        BuyerInvNo: Code[20];
        OtherInvNo: Code[20];
    begin
        BuyerInvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, OldDocument);
        MSDSTestLibrary.CreateCustomer(Customer, true, 'other@example.com', MSDSTestLibrary.GetTestCountryCode(OldDocument."Language Code"));
        OtherInvNo := MSDSTestLibrary.CreatePostedInvoice(Customer."No.", Item."No.", 1);
        SetInvoiceQuantity(OtherInvNo, 0);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", OldDocument."Language Code", 'V2', NewDocument);

        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", NewDocument."Entry No.");
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        SalesInvoiceHeader.Get(BuyerInvNo);
        Assert.AreEqual(SalesInvoiceHeader."Sell-to Customer No.", MSDSDispatch."Customer No.", 'Only the buyer must get the update.');
    end;

    [Test]
    procedure SupersededVersionCannotBeActivated()
    var
        Item: Record Item;
        OldDocument: Record "MSDS SDS Version";
        NewDocument: Record "MSDS SDS Version";
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        CreateTwoVersions(Item, OldDocument, NewDocument);
        Commit();
        OldDocument.Get(OldDocument."Entry No.");

        asserterror MSDSDocumentMgt.Activate(OldDocument);

        Assert.ExpectedError('cannot be activated');
        NewDocument.Get(NewDocument."Entry No.");
        Assert.AreEqual(NewDocument.Status::Active, NewDocument.Status, 'The new version must stay active.');
        MSDSDispatch.SetRange("Trigger Document Entry No.", OldDocument."Entry No.");
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure ActivateIsEnabledOnlyForDraftAndExpired()
    var
        Item: Record Item;
        OldDocument: Record "MSDS SDS Version";
        NewDocument: Record "MSDS SDS Version";
        DraftDocument: Record "MSDS SDS Version";
    begin
        CreateTwoVersions(Item, OldDocument, NewDocument);
        MSDSTestLibrary.CreateDocument(Item."No.", NewDocument."Language Code", DraftDocument);

        Assert.IsFalse(IsActivateEnabled(OldDocument), 'Activate must be disabled for a superseded document.');
        Assert.IsFalse(IsActivateEnabled(NewDocument), 'Activate must be disabled for the active document.');
        Assert.IsTrue(IsActivateEnabled(DraftDocument), 'Activate must be enabled for a draft.');
    end;

    [Test]
    procedure RevisionDateIsRequiredForActivation()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
    begin
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        SDSVersion.Validate("Revision Date", 0D);
        SDSVersion.Modify();

        asserterror MSDSDocumentMgt.Activate(SDSVersion);

        Assert.ExpectedError('Revision Date');
    end;

    [Test]
    procedure EarlierRevisionCannotReplaceNewerOne()
    var
        Item: Record Item;
        ActiveDocument: Record "MSDS SDS Version";
        DraftDocument: Record "MSDS SDS Version";
    begin
        CreateActiveAndDraft(Item, ActiveDocument, DraftDocument, Today() - 10, Today() - 20);

        // No confirm handler: the check must come before the question.
        asserterror MSDSDocumentMgt.ActivateWithConfirmation(DraftDocument);

        Assert.ExpectedError('is earlier than');
    end;

    [Test]
    procedure SameOrLaterRevisionReplacesActiveOne()
    var
        Item: Record Item;
        ActiveDocument: Record "MSDS SDS Version";
        SameDateDraft: Record "MSDS SDS Version";
        LaterDraft: Record "MSDS SDS Version";
    begin
        CreateActiveAndDraft(Item, ActiveDocument, SameDateDraft, Today() - 10, Today() - 10);
        MSDSDocumentMgt.Activate(SameDateDraft);
        Assert.AreEqual(SameDateDraft.Status::Active, SameDateDraft.Status, 'The same revision date must be allowed.');

        MSDSTestLibrary.CreateDocument(Item."No.", ActiveDocument."Language Code", LaterDraft);
        MSDSDocumentMgt.Activate(LaterDraft);
        Assert.AreEqual(LaterDraft.Status::Active, LaterDraft.Status, 'A later revision date must be allowed.');
    end;

    [Test]
    procedure RevisionOfOtherLanguageIsNotCompared()
    var
        Item: Record Item;
        ActiveDocument: Record "MSDS SDS Version";
        OtherLanguageDraft: Record "MSDS SDS Version";
    begin
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', ActiveDocument);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode('MSDS2'), OtherLanguageDraft);
        OtherLanguageDraft.Validate("Revision Date", Today() - 100);
        OtherLanguageDraft.Modify();

        MSDSDocumentMgt.Activate(OtherLanguageDraft);

        Assert.AreEqual(OtherLanguageDraft.Status::Active, OtherLanguageDraft.Status, 'Each language has its own revisions.');
    end;

    [Test]
    procedure ExpiredDocumentCanBeActivatedAgain()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
    begin
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
        SDSVersion.Status := SDSVersion.Status::Expired;
        SDSVersion."Valid Until" := Today() + 30;
        SDSVersion.Modify();

        MSDSDocumentMgt.Activate(SDSVersion);

        Assert.AreEqual(SDSVersion.Status::Active, SDSVersion.Status, 'An extended document must be usable again.');
    end;

    local procedure CreateTwoVersions(var Item: Record Item; var OldDocument: Record "MSDS SDS Version"; var NewDocument: Record "MSDS SDS Version")
    begin
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', OldDocument);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V2', NewDocument);
    end;

    local procedure CreateActiveAndDraft(var Item: Record Item; var ActiveDocument: Record "MSDS SDS Version"; var DraftDocument: Record "MSDS SDS Version"; ActiveRevisionDate: Date; DraftRevisionDate: Date)
    var
        LanguageCode: Code[10];
    begin
        LanguageCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocument(Item."No.", LanguageCode, ActiveDocument);
        ActiveDocument.Validate("Revision Date", ActiveRevisionDate);
        MSDSDocumentMgt.Activate(ActiveDocument);
        MSDSTestLibrary.CreateDocument(Item."No.", LanguageCode, DraftDocument);
        DraftDocument.Validate("Revision Date", DraftRevisionDate);
        DraftDocument.Modify();
    end;

    local procedure SetInvoiceQuantity(InvNo: Code[20]; NewQuantity: Decimal)
    var
        SalesInvoiceLine: Record "Sales Invoice Line";
    begin
        SalesInvoiceLine.SetRange("Document No.", InvNo);
        SalesInvoiceLine.ModifyAll(Quantity, NewQuantity);
    end;

    local procedure IsActivateEnabled(SDSVersion: Record "MSDS SDS Version") IsEnabled: Boolean
    var
        DocumentCard: TestPage "MSDS SDS Version Card";
    begin
        DocumentCard.OpenView();
        DocumentCard.GoToRecord(SDSVersion);
        IsEnabled := DocumentCard.Activate.Enabled();
        DocumentCard.Close();
    end;
}
