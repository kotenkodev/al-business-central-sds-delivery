namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Senders;
using MsdsDispatch.Setup;
using System.TestLibraries.Utilities;

codeunit 50571 "MSDS Test Recovery"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure QueuedDispatchUsesCurrentEmail()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        CreateDispatch(Item, true, MSDSDispatch);
        SetCustomerEmail(MSDSDispatch."Customer No.", 'new@example.com');

        Process(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'The dispatch must be sent.');
        Assert.AreEqual('new@example.com', MSDSDispatch."Recipient Email", 'The dispatch must show the address it was sent to.');
    end;

    [Test]
    procedure ClearedEmailFailsWithoutRetries()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        CreateDispatch(Item, true, MSDSDispatch);
        SetCustomerEmail(MSDSDispatch."Customer No.", '');

        Process(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'A dispatch without an address must fail.');
        Assert.AreEqual('No recipient email', MSDSDispatch."Error Text", 'The error must name the reason.');
        Assert.AreEqual(0, MSDSDispatch."Retry Count", 'Retries cannot help without an address.');
    end;

    [Test]
    procedure InterruptedDispatchFailsAndCanBeRetried()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        CreateDispatch(Item, true, MSDSDispatch);
        SetProcessingSince(MSDSDispatch, CurrentDateTime() - 2 * 60 * 60 * 1000);

        Process(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'An interrupted dispatch must fail, not be sent again.');
        Assert.IsTrue(MSDSDispatch."Error Text".Contains('interrupted'), 'The error must explain what happened.');
        MSDSDispatchMgt.RetryDispatch(MSDSDispatch);
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'The user must be able to retry it.');
    end;

    [Test]
    procedure RecentProcessingDispatchIsLeftAlone()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        CreateDispatch(Item, true, MSDSDispatch);
        SetProcessingSince(MSDSDispatch, CurrentDateTime() - 5 * 60 * 1000);

        Process(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Processing, MSDSDispatch.Status, 'Another session may still be sending it.');
        MSDSDispatch.Delete(true);
    end;

    [Test]
    procedure ActivationWaitsForAllMissingDocuments()
    var
        FirstItem: Record Item;
        SecondItem: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        SalesInvoiceLine: Record "Sales Invoice Line";
        InvNo: Code[20];
    begin
        ConfigureSender();
        MSDSTestLibrary.CreateMSDSItem(SecondItem, true);
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, false, 2, FirstItem, MSDSDocument);
        SalesInvoiceLine.Get(InvNo, 20000);
        SalesInvoiceLine."No." := SecondItem."No.";
        SalesInvoiceLine.Modify();
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        ActivateNewDocument(FirstItem."No.", MSDSTestLibrary.GetTestLanguageCode());

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'One MSDS is still missing.');
        Assert.IsFalse(MSDSDispatch."Error Text".Contains(FirstItem."No."), 'The error must not name the item that has an MSDS now.');
        Assert.IsTrue(MSDSDispatch."Error Text".Contains(SecondItem."No."), 'The error must name the missing item.');

        ActivateNewDocument(SecondItem."No.", MSDSTestLibrary.GetTestLanguageCode());

        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'All MSDS are active now.');
    end;

    [Test]
    procedure ActivationOfOtherItemOrLanguageRetriesNothing()
    var
        Item: Record Item;
        OtherItem: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        CreateDispatch(Item, false, MSDSDispatch);
        MSDSTestLibrary.CreateMSDSItem(OtherItem, true);

        ActivateNewDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode('MSDS2'));
        ActivateNewDocument(OtherItem."No.", MSDSTestLibrary.GetTestLanguageCode());

        MSDSDispatch.Get(MSDSDispatch."Entry No.");
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'The dispatch still has no MSDS.');
    end;

    [Test]
    procedure ActivationDoesNotRetryDispatchThatFailedOnSending()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        CreateDispatch(Item, true, MSDSDispatch);
        MSDSDispatch.Status := MSDSDispatch.Status::Failed;
        MSDSDispatch.Modify();

        ActivateNewDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode());

        MSDSDispatch.Get(MSDSDispatch."Entry No.");
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'A sending error is retried by the user.');
    end;

    [Test]
    procedure WaitingInvoicesOfOneCustomerSendDocumentOnce()
    var
        Item: Record Item;
        FirstDispatch: Record "MSDS Dispatch";
        SecondDispatch: Record "MSDS Dispatch";
        SecondInvNo: Code[20];
    begin
        CreateDispatch(Item, false, FirstDispatch);
        SecondInvNo := MSDSTestLibrary.CreatePostedInvoice(FirstDispatch."Customer No.", Item."No.", 1);
        MSDSDispatchMgt.CreateInvoiceDispatch(SecondInvNo);
        ActivateNewDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode());

        Process(FirstDispatch);

        SecondDispatch.SetRange("Sales Invoice No.", SecondInvNo);
        SecondDispatch.FindFirst();
        Assert.AreEqual(FirstDispatch.Status::Sent, FirstDispatch.Status, 'The first dispatch must be sent.');
        Assert.AreEqual(SecondDispatch.Status::Skipped, SecondDispatch.Status, 'The customer already has the document.');
    end;

    local procedure CreateDispatch(var Item: Record Item; WithDocument: Boolean; var MSDSDispatch: Record "MSDS Dispatch")
    var
        MSDSDocument: Record "MSDS Document";
        InvNo: Code[20];
    begin
        ConfigureSender();
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'old@example.com', true, WithDocument, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        MSDSDispatch.Reset();
    end;

    local procedure ActivateNewDocument(ItemNo: Code[20]; LanguageCode: Code[10])
    var
        MSDSDocument: Record "MSDS Document";
        MSDSDocumentMgt: Codeunit "MSDS Document Mgt";
    begin
        MSDSTestLibrary.CreateDocument(ItemNo, LanguageCode, MSDSDocument);
        MSDSDocumentMgt.Activate(MSDSDocument);
    end;

    local procedure SetCustomerEmail(CustomerNo: Code[20]; Email: Text[80])
    var
        Customer: Record Customer;
    begin
        Customer.Get(CustomerNo);
        Customer."E-Mail" := Email;
        Customer.Modify();
    end;

    local procedure SetProcessingSince(var MSDSDispatch: Record "MSDS Dispatch"; ProcessingSince: DateTime)
    begin
        MSDSDispatch.Status := MSDSDispatch.Status::Processing;
        MSDSDispatch."Processing Since" := ProcessingSince;
        MSDSDispatch.Modify();
    end;

    local procedure Process(var MSDSDispatch: Record "MSDS Dispatch")
    begin
        Commit();
        MSDSDispatchProcessor.ProcessAllNow();
        MSDSDispatch.Get(MSDSDispatch."Entry No.");
    end;

    local procedure ConfigureSender()
    var
        MSDSSetup: Record "MSDS Setup";
    begin
        MSDSSetup.GetSetup();
        MSDSSetup.Enabled := true;
        MSDSSetup."Sender Type" := Enum::"MSDS Sender Type"::Stub;
        MSDSSetup."Max Retries" := 3;
        MSDSSetup.Modify();
    end;
}
