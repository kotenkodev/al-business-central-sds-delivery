namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50568 "MSDS Test Activate Confirm"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";
        ConfirmReply: Boolean;
        ConfirmQuestion: Text;

    [Test]
    [HandlerFunctions('ConfirmHandler')]
    procedure ActivatingNewVersionAsksWithRecipientCount()
    var
        Item: Record Item;
        NewDocument: Record "MSDS Document";
    begin
        PrepareNewVersion(Item, NewDocument, 2);
        ConfirmReply := true;

        ActivateFromCard(NewDocument);

        Assert.IsTrue(ConfirmQuestion.Contains(Item."No."), 'The question must name the item.');
        Assert.IsTrue(ConfirmQuestion.Contains(' 2 customers'), 'The question must give the number of customers that get the update.');
        NewDocument.Get(NewDocument."Entry No.");
        Assert.AreEqual(NewDocument.Status::Active, NewDocument.Status, 'The document must be active after the user confirms.');
        Assert.AreEqual(2, CountUpdateDispatches(NewDocument), 'Each customer from the question must get an update dispatch.');
    end;

    [Test]
    [HandlerFunctions('ConfirmHandler')]
    procedure CancellingKeepsDocumentDraftAndSendsNothing()
    var
        Item: Record Item;
        NewDocument: Record "MSDS Document";
    begin
        PrepareNewVersion(Item, NewDocument, 1);
        ConfirmReply := false;

        ActivateFromCard(NewDocument);

        NewDocument.Get(NewDocument."Entry No.");
        Assert.AreEqual(NewDocument.Status::Draft, NewDocument.Status, 'The document must stay a draft when the user cancels.');
        Assert.AreEqual(0, CountUpdateDispatches(NewDocument), 'No update must be queued when the user cancels.');
    end;

    [Test]
    procedure FirstDocumentOfItemActivatesWithoutQuestion()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);

        ActivateFromCard(MSDSDocument);

        MSDSDocument.Get(MSDSDocument."Entry No.");
        Assert.AreEqual(MSDSDocument.Status::Active, MSDSDocument.Status, 'The first document of an item must activate without a question.');
    end;

    [Test]
    [HandlerFunctions('ConfirmHandler')]
    procedure FirstDocumentWithWaitingDispatchAsks()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, false, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        ConfirmReply := false;

        ActivateFromCard(MSDSDocument);

        Assert.IsTrue(ConfirmQuestion.Contains('will be retried: 1'), 'The question must show the number of waiting dispatches.');
        MSDSDocument.Get(MSDSDocument."Entry No.");
        Assert.AreEqual(MSDSDocument.Status::Draft, MSDSDocument.Status, 'Cancelling must keep the draft.');
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Cancelling must not retry the dispatch.');
    end;

    [Test]
    procedure NewVersionWithoutRecipientsActivatesWithoutQuestion()
    var
        Item: Record Item;
        NewDocument: Record "MSDS Document";
    begin
        PrepareNewVersion(Item, NewDocument, 0);

        ActivateFromCard(NewDocument);

        NewDocument.Get(NewDocument."Entry No.");
        Assert.AreEqual(NewDocument.Status::Active, NewDocument.Status, 'A new version that nobody gets must activate without a question.');
    end;

    [Test]
    procedure CountUpdateRecipientsMatchesCreatedDispatches()
    var
        Item: Record Item;
        NewDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
        RecipientCount: Integer;
    begin
        PrepareNewVersion(Item, NewDocument, 3);

        RecipientCount := MSDSDispatchMgt.CountUpdateRecipients(NewDocument);
        MSDSDocumentMgt.Activate(NewDocument);

        Assert.AreEqual(3, RecipientCount, 'Three customers received the item.');
        Assert.AreEqual(RecipientCount, CountUpdateDispatches(NewDocument), 'The count must match the update dispatches that activation creates.');
        Assert.AreEqual(0, MSDSDispatchMgt.CountUpdateRecipients(NewDocument), 'Customers that already have the update are not counted again.');
    end;

    local procedure PrepareNewVersion(var Item: Record Item; var NewDocument: Record "MSDS Document"; CustomerCount: Integer)
    var
        Customer: Record Customer;
        OldDocument: Record "MSDS Document";
        LangCode: Code[10];
        i: Integer;
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        for i := 1 to CustomerCount do begin
            MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
            MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);
        end;
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', OldDocument);

        MSDSTestLibrary.CreateDocument(Item."No.", LangCode, NewDocument);
        NewDocument.Validate("Version No.", 'V2');
        NewDocument.Modify();
    end;

    local procedure ActivateFromCard(MSDSDocument: Record "MSDS Document")
    var
        DocumentCard: TestPage "MSDS Document Card";
    begin
        DocumentCard.OpenEdit();
        DocumentCard.GoToRecord(MSDSDocument);
        DocumentCard.Activate.Invoke();
        DocumentCard.Close();
    end;

    local procedure CountUpdateDispatches(NewDocument: Record "MSDS Document"): Integer
    var
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", NewDocument."Entry No.");
        exit(MSDSDispatch.Count());
    end;

    [ConfirmHandler]
    procedure ConfirmHandler(Question: Text[1024]; var Reply: Boolean)
    begin
        ConfirmQuestion := Question;
        Reply := ConfirmReply;
    end;
}
