namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Senders;
using MsdsDispatch.Setup;
using System.TestLibraries.Utilities;

codeunit 50580 "MSDS Test Manual Send"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
        MSDSTestLibrary: Codeunit "MSDS Test Library";
        DialogCustomerNo: Code[20];
        LookupDocumentEntryNo: Integer;
        DialogEmail: Text;
        LastMessage: Text;

    [Test]
    procedure ManualDispatchRepeatsReceivedDocument()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        Prepare(Customer, Item, MSDSDocument);
        SendManually(Customer."No.", 'first@example.com', MSDSDocument, MSDSDispatch);

        SendManually(Customer."No.", 'second@example.com', MSDSDocument, MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'A document that the customer already has must be sent again by hand.');
        Assert.AreEqual(MSDSDispatch.Reason::Manual, MSDSDispatch.Reason, 'The reason must be Manual.');
        Assert.AreEqual('second@example.com', MSDSDispatch."Recipient Email", 'The chosen email must be kept.');
    end;

    [Test]
    procedure ManualDispatchCountsAsReceived()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        InvNo: Code[20];
    begin
        Prepare(Customer, Item, MSDSDocument);
        SendManually(Customer."No.", Customer."E-Mail", MSDSDocument, MSDSDispatch);

        InvNo := MSDSTestLibrary.CreatePostedInvoice(Customer."No.", Item."No.", 1);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.Reset();
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure ManualDispatchIgnoresAutomaticSettings()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        Prepare(Customer, Item, MSDSDocument);
        Customer."MSDS Dispatch Enabled" := false;
        Customer.Modify();
        Item."MSDS Required" := false;
        Item.Modify();

        SendManually(Customer."No.", Customer."E-Mail", MSDSDocument, MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'The settings for automatic sending must not stop a manual dispatch.');
    end;

    [Test]
    procedure RetryKeepsChosenEmail()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        Prepare(Customer, Item, MSDSDocument);
        ConfigureSender(Enum::"MSDS Sender Type"::Failing, 1);
        SendManually(Customer."No.", 'chosen@example.com', MSDSDocument, MSDSDispatch);
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'The failing sender must fail the dispatch.');
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);

        SendNow(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'Send Now must send a failed dispatch.');
        Assert.AreEqual('chosen@example.com', MSDSDispatch."Recipient Email", 'Retry must keep the chosen email.');
    end;

    [Test]
    procedure SendNowLeavesTheRestOfTheQueue()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        OtherDispatch: Record "MSDS Dispatch";
    begin
        Prepare(Customer, Item, MSDSDocument);
        CreateManual(Customer."No.", Customer."E-Mail", MSDSDocument, OtherDispatch);
        CreateManual(Customer."No.", Customer."E-Mail", MSDSDocument, MSDSDispatch);

        SendNow(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'The selected dispatch must be sent.');
        OtherDispatch.Get(OtherDispatch."Entry No.");
        Assert.AreEqual(OtherDispatch.Status::Queued, OtherDispatch.Status, 'A dispatch that was not selected must stay queued.');
        OtherDispatch.Delete(true);
    end;

    [Test]
    procedure SendNowKeepsDispatchWithoutDocumentFailed()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        InvNo: Code[20];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, false, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();

        SendNow(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Without an active document nothing can be sent.');
        Assert.IsTrue(MSDSDispatchProcessor.GetSummary().Contains('Failed: 1'), 'The summary must count the failed dispatch.');
    end;

    [Test]
    procedure OnlyActiveDocumentsCanBeSent()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
    begin
        Prepare(Customer, Item, MSDSDocument);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        MSDSDocument.SetRecFilter();

        asserterror MSDSDispatchMgt.CreateManualDispatch(Customer."No.", Customer."E-Mail", MSDSDocument);

        Assert.ExpectedError('Only active documents can be sent');
    end;

    [Test]
    procedure DocumentsOfOneEmailMustHaveOneLanguage()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        OtherDocument: Record "MSDS Document";
        SelectedDocument: Record "MSDS Document";
    begin
        Prepare(Customer, Item, MSDSDocument);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode('MSDST2'), 'V1', OtherDocument);
        SelectedDocument.SetFilter("Entry No.", '%1|%2', MSDSDocument."Entry No.", OtherDocument."Entry No.");

        asserterror MSDSDispatchMgt.CreateManualDispatch(Customer."No.", Customer."E-Mail", SelectedDocument);

        Assert.ExpectedError('must be in the same language');
    end;

    [Test]
    procedure TurnedOffSetupStopsManualSend()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSSetup: Record "MSDS Setup";
    begin
        Prepare(Customer, Item, MSDSDocument);
        MSDSSetup.GetSetup();
        MSDSSetup.Enabled := false;
        MSDSSetup.Modify();
        MSDSDocument.SetRecFilter();

        asserterror MSDSDispatchMgt.CreateManualDispatch(Customer."No.", Customer."E-Mail", MSDSDocument);

        Assert.ExpectedError('turned off');
        MSDSTestLibrary.EnsureMSDSEnabled();
    end;

    [Test]
    procedure ManualEmailDoesNotMentionDelivery()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSEmailBuilder: Codeunit "MSDS Email Builder";
        Subject: Text;
        Body: Text;
    begin
        Prepare(Customer, Item, MSDSDocument);
        CreateManual(Customer."No.", Customer."E-Mail", MSDSDocument, MSDSDispatch);

        MSDSEmailBuilder.Build(MSDSDispatch, Subject, Body);

        Assert.AreEqual('Safety Data Sheets', Subject, 'The subject must not name an order or invoice.');
        Assert.IsTrue(Body.Contains('for our products'), 'The body must have the text of a manual dispatch.');
        Assert.IsFalse(Body.Contains('delivered to you'), 'The body must not say that the products were delivered.');
        Assert.IsTrue(Body.Contains('<td>' + Item."No." + '</td>'), 'The body must list the item.');
        MSDSDispatch.Delete(true);
    end;

    [Test]
    [HandlerFunctions('SendDialogHandler,MessageHandler')]
    procedure DocumentCardSendsToChosenCustomer()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        DocumentCard: TestPage "MSDS Document Card";
    begin
        Prepare(Customer, Item, MSDSDocument);
        DialogCustomerNo := Customer."No.";
        Commit();

        DocumentCard.OpenView();
        DocumentCard.GoToRecord(MSDSDocument);
        DocumentCard.SendToCustomer.Invoke();

        Assert.AreEqual(Customer."E-Mail", DialogEmail, 'The email must come from the customer card.');
        FindManualDispatch(Customer."No.", MSDSDispatch);
        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'The document must be sent at once.');
        Assert.IsTrue(LastMessage.Contains(Customer."E-Mail"), 'The message must name the recipient.');
    end;

    [Test]
    [HandlerFunctions('FixedCustomerDialogHandler,DocumentLookupHandler,MessageHandler')]
    procedure CustomerGetsDocumentsChosenFromTheList()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
    begin
        Prepare(Customer, Item, MSDSDocument);
        LookupDocumentEntryNo := MSDSDocument."Entry No.";
        Commit();

        MSDSDispatchMgt.SendToCustomer(Customer."No.");

        FindManualDispatch(Customer."No.", MSDSDispatch);
        Assert.AreEqual('changed@example.com', MSDSDispatch."Recipient Email", 'The email entered in the dialog must be used.');
        Assert.AreEqual(MSDSDocument."Language Code", MSDSDispatch."Language Code", 'The language must come from the country of the customer.');
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(MSDSDocument."Entry No.", MSDSDispatchLine."MSDS Document Entry No.", 'The chosen document must be sent.');
    end;

    [ModalPageHandler]
    procedure SendDialogHandler(var SendDialog: TestPage "MSDS Send Dialog")
    begin
        SendDialog.CustomerNoField.SetValue(DialogCustomerNo);
        DialogEmail := SendDialog.RecipientEmailField.Value();
        SendDialog.OK().Invoke();
    end;

    [ModalPageHandler]
    procedure FixedCustomerDialogHandler(var SendDialog: TestPage "MSDS Send Dialog")
    begin
        Assert.IsFalse(SendDialog.CustomerNoField.Editable(), 'The customer of the card must be fixed.');
        SendDialog.RecipientEmailField.SetValue('changed@example.com');
        SendDialog.OK().Invoke();
    end;

    [ModalPageHandler]
    procedure DocumentLookupHandler(var DocumentList: TestPage "MSDS Document List")
    begin
        DocumentList.GoToKey(LookupDocumentEntryNo);
        DocumentList.OK().Invoke();
    end;

    [MessageHandler]
    procedure MessageHandler(MessageText: Text[1024])
    begin
        LastMessage := MessageText;
    end;

    local procedure Prepare(var Customer: Record Customer; var Item: Record Item; var MSDSDocument: Record "MSDS Document")
    var
        LanguageCode: Code[10];
    begin
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
        LanguageCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(LanguageCode));
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LanguageCode, 'V1', MSDSDocument);
    end;

    local procedure SendManually(CustomerNo: Code[20]; Email: Text[80]; MSDSDocument: Record "MSDS Document"; var MSDSDispatch: Record "MSDS Dispatch")
    begin
        CreateManual(CustomerNo, Email, MSDSDocument, MSDSDispatch);
        SendNow(MSDSDispatch);
    end;

    local procedure CreateManual(CustomerNo: Code[20]; Email: Text[80]; MSDSDocument: Record "MSDS Document"; var MSDSDispatch: Record "MSDS Dispatch")
    begin
        MSDSDocument.SetRecFilter();
        MSDSDispatch.Reset();
        MSDSDispatch.Get(MSDSDispatchMgt.CreateManualDispatch(CustomerNo, Email, MSDSDocument));
    end;

    local procedure SendNow(var MSDSDispatch: Record "MSDS Dispatch")
    var
        SelectedDispatch: Record "MSDS Dispatch";
    begin
        Commit();
        SelectedDispatch.SetRange("Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchProcessor.SendNow(SelectedDispatch);
        MSDSDispatch.Get(MSDSDispatch."Entry No.");
    end;

    local procedure FindManualDispatch(CustomerNo: Code[20]; var MSDSDispatch: Record "MSDS Dispatch")
    begin
        MSDSDispatch.SetRange("Customer No.", CustomerNo);
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Manual);
        MSDSDispatch.FindFirst();
    end;

    local procedure ConfigureSender(SenderType: Enum "MSDS Sender Type"; MaxRetries: Integer)
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        MSDSSetup.Enabled := true;
        MSDSSetup."Storage Type" := MSDSSetup."Storage Type"::Blob;
        MSDSSetup."Sender Type" := SenderType;
        MSDSSetup."Max Retries" := MaxRetries;
        MSDSSetup.Modify();
    end;
}
