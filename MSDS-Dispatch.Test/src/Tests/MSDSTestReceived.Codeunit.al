namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Senders;
using MsdsDispatch.Setup;
using System.TestLibraries.Utilities;

codeunit 50569 "MSDS Test Received"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure RepeatOrderCreatesNoDispatch()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        InvNo: Code[20];
    begin
        Prepare(Customer, Item, MSDSDocument);
        SendInvoiceDispatch(Customer."No.", Item."No.");

        InvNo := MSDSTestLibrary.CreatePostedInvoice(Customer."No.", Item."No.", 1);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure FailedDispatchDoesNotCountAsReceived()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        Prepare(Customer, Item, MSDSDocument);
        ConfigureSender(Enum::"MSDS Sender Type"::Failing, 1);
        SendInvoiceDispatch(Customer."No.", Item."No.");
        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);

        CreateInvoiceDispatch(Customer."No.", Item."No.", MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'A document that was not sent must be queued again.');
    end;

    [Test]
    procedure OtherCustomerStillGetsDocument()
    var
        Customer: Record Customer;
        OtherCustomer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        Prepare(Customer, Item, MSDSDocument);
        SendInvoiceDispatch(Customer."No.", Item."No.");
        MSDSTestLibrary.CreateCustomer(OtherCustomer, true, 'other@example.com', Customer."Country/Region Code");

        CreateInvoiceDispatch(OtherCustomer."No.", Item."No.", MSDSDispatch);
        Process(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'Another customer must get the document.');
    end;

    [Test]
    procedure QueuedDispatchSendsVersionActiveAtSending()
    var
        Customer: Record Customer;
        Item: Record Item;
        OldDocument: Record "MSDS Document";
        NewDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        InvoiceDispatchEntryNo: Integer;
    begin
        Prepare(Customer, Item, OldDocument);
        CreateInvoiceDispatch(Customer."No.", Item."No.", MSDSDispatch);
        InvoiceDispatchEntryNo := MSDSDispatch."Entry No.";
        MSDSTestLibrary.CreateActiveDocument(Item."No.", OldDocument."Language Code", 'V2', NewDocument);

        Process(MSDSDispatch);

        // The new version is also queued as an update. The customer must get it once.
        Assert.AreEqual(1, CountSentLines(Customer."No.", NewDocument."Entry No."), 'The customer must get the new version once.');
        Assert.AreEqual(0, CountSentLines(Customer."No.", OldDocument."Entry No."), 'The old version must not be sent.');
        MSDSDispatch.Get(InvoiceDispatchEntryNo);
        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'The invoice dispatch comes first in the queue.');
        MSDSDispatchLine.Get(InvoiceDispatchEntryNo, 10000);
        Assert.AreEqual('V2', MSDSDispatchLine."Version No.", 'The line must show the version that was sent.');
    end;

    [Test]
    procedure NewVersionIsSentToCustomerWithOldVersion()
    var
        Customer: Record Customer;
        Item: Record Item;
        OldDocument: Record "MSDS Document";
        NewDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        Prepare(Customer, Item, OldDocument);
        SendInvoiceDispatch(Customer."No.", Item."No.");
        MSDSTestLibrary.CreateActiveDocument(Item."No.", OldDocument."Language Code", 'V2', NewDocument);
        FindUpdateDispatch(NewDocument."Entry No.", MSDSDispatch);

        Process(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'The new version must be sent.');
        Assert.AreEqual(1, CountSentLines(Customer."No.", NewDocument."Entry No."), 'The customer must get the new version once.');
    end;

    [Test]
    procedure TwoQueuedInvoicesSendOneEmail()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        FirstDispatch: Record "MSDS Dispatch";
        SecondDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
    begin
        Prepare(Customer, Item, MSDSDocument);
        CreateInvoiceDispatch(Customer."No.", Item."No.", FirstDispatch);
        CreateInvoiceDispatch(Customer."No.", Item."No.", SecondDispatch);

        Process(FirstDispatch);

        SecondDispatch.Get(SecondDispatch."Entry No.");
        Assert.AreEqual(FirstDispatch.Status::Sent, FirstDispatch.Status, 'The first dispatch must be sent.');
        Assert.AreEqual(SecondDispatch.Status::Skipped, SecondDispatch.Status, 'The second dispatch has nothing new to send.');
        MSDSDispatchLine.Get(SecondDispatch."Entry No.", 10000);
        Assert.AreEqual(MSDSDispatchLine."Line Status"::"Already Received", MSDSDispatchLine."Line Status", 'The line must show why it was not sent.');
    end;

    [Test]
    procedure InvoiceWithReceivedAndNewItemListsOnlyNewItem()
    var
        Customer: Record Customer;
        ReceivedItem: Record Item;
        NewItem: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        InvNo: Code[20];
    begin
        Prepare(Customer, ReceivedItem, MSDSDocument);
        CreateItemWithDocument(NewItem, MSDSDocument."Language Code");
        SendInvoiceDispatch(Customer."No.", ReceivedItem."No.");

        InvNo := CreateInvoiceWithTwoItems(Customer."No.", ReceivedItem."No.", NewItem."No.");
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        FindInvoiceDispatch(InvNo, MSDSDispatch);
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(NewItem."No.", MSDSDispatchLine."Item No.", 'Only the item without a received document must be listed.');
    end;

    [Test]
    procedure EmailLeavesOutItemReceivedWhileQueued()
    var
        Customer: Record Customer;
        ReceivedItem: Record Item;
        NewItem: Record Item;
        MSDSDocument: Record "MSDS Document";
        FirstDispatch: Record "MSDS Dispatch";
        SecondDispatch: Record "MSDS Dispatch";
        MSDSEmailBuilder: Codeunit "MSDS Email Builder";
        InvNo: Code[20];
        Subject: Text;
        Body: Text;
    begin
        Prepare(Customer, ReceivedItem, MSDSDocument);
        CreateItemWithDocument(NewItem, MSDSDocument."Language Code");
        CreateInvoiceDispatch(Customer."No.", ReceivedItem."No.", FirstDispatch);
        InvNo := CreateInvoiceWithTwoItems(Customer."No.", ReceivedItem."No.", NewItem."No.");
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        Process(FirstDispatch);

        FindInvoiceDispatch(InvNo, SecondDispatch);
        Assert.AreEqual(SecondDispatch.Status::Sent, SecondDispatch.Status, 'The new item must be sent.');
        MSDSEmailBuilder.Build(SecondDispatch, Subject, Body);
        Assert.IsTrue(Body.Contains(NewItem."No."), 'The email must list the new item.');
        Assert.IsFalse(Body.Contains(ReceivedItem."No."), 'The email must not list the item the customer already has.');
    end;

    [Test]
    procedure DocumentExpiredInQueueFailsWithoutRetries()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        Prepare(Customer, Item, MSDSDocument);
        CreateInvoiceDispatch(Customer."No.", Item."No.", MSDSDispatch);
        MSDSDocument.Get(MSDSDocument."Entry No.");
        MSDSDocument."Valid Until" := Today() - 1;
        MSDSDocument.Modify();

        Process(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'An expired document must not be sent.');
        Assert.AreEqual(0, MSDSDispatch."Retry Count", 'Retries cannot help when the document is missing.');
        Assert.IsTrue(MSDSDispatch."Error Text".Contains(Item."No."), 'The error must name the item.');
    end;

    [Test]
    procedure UpdateForInactiveDocumentIsSkipped()
    var
        Customer: Record Customer;
        Item: Record Item;
        OldDocument: Record "MSDS Document";
        NewDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        Prepare(Customer, Item, OldDocument);
        MSDSTestLibrary.CreatePostedInvoice(Customer."No.", Item."No.", 1);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", OldDocument."Language Code", 'V2', NewDocument);
        FindUpdateDispatch(NewDocument."Entry No.", MSDSDispatch);
        NewDocument.Status := NewDocument.Status::Expired;
        NewDocument.Modify();

        Process(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Skipped, MSDSDispatch.Status, 'An update for an inactive document must be skipped.');
    end;

    [Test]
    procedure RetryAfterSendingErrorTakesNewVersion()
    var
        Customer: Record Customer;
        Item: Record Item;
        OldDocument: Record "MSDS Document";
        NewDocument: Record "MSDS Document";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
    begin
        Prepare(Customer, Item, OldDocument);
        ConfigureSender(Enum::"MSDS Sender Type"::Failing, 3);
        CreateInvoiceDispatch(Customer."No.", Item."No.", MSDSDispatch);
        Process(MSDSDispatch);
        Assert.AreEqual(1, MSDSDispatch."Retry Count", 'The first attempt must fail.');
        MSDSTestLibrary.CreateActiveDocument(Item."No.", OldDocument."Language Code", 'V2', NewDocument);

        ConfigureSender(Enum::"MSDS Sender Type"::Stub, 3);
        Process(MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Sent, MSDSDispatch.Status, 'The retry must be sent.');
        MSDSDispatchLine.Get(MSDSDispatch."Entry No.", 10000);
        Assert.AreEqual(NewDocument."Entry No.", MSDSDispatchLine."MSDS Document Entry No.", 'The retry must send the new version.');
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

    local procedure CreateItemWithDocument(var Item: Record Item; LanguageCode: Code[10])
    var
        MSDSDocument: Record "MSDS Document";
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LanguageCode, 'V1', MSDSDocument);
    end;

    local procedure SendInvoiceDispatch(CustomerNo: Code[20]; ItemNo: Code[20])
    var
        MSDSDispatch: Record "MSDS Dispatch";
    begin
        CreateInvoiceDispatch(CustomerNo, ItemNo, MSDSDispatch);
        Process(MSDSDispatch);
    end;

    local procedure CreateInvoiceDispatch(CustomerNo: Code[20]; ItemNo: Code[20]; var MSDSDispatch: Record "MSDS Dispatch")
    var
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.CreatePostedInvoice(CustomerNo, ItemNo, 1);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        FindInvoiceDispatch(InvNo, MSDSDispatch);
    end;

    local procedure CreateInvoiceWithTwoItems(CustomerNo: Code[20]; FirstItemNo: Code[20]; SecondItemNo: Code[20]) InvNo: Code[20]
    var
        SalesInvoiceLine: Record "Sales Invoice Line";
    begin
        InvNo := MSDSTestLibrary.CreatePostedInvoice(CustomerNo, FirstItemNo, 2);
        SalesInvoiceLine.Get(InvNo, 20000);
        SalesInvoiceLine."No." := SecondItemNo;
        SalesInvoiceLine.Modify();
    end;

    local procedure Process(var MSDSDispatch: Record "MSDS Dispatch")
    begin
        Commit();
        MSDSDispatchProcessor.ProcessAllNow();
        MSDSDispatch.Get(MSDSDispatch."Entry No.");
    end;

    local procedure FindInvoiceDispatch(InvNo: Code[20]; var MSDSDispatch: Record "MSDS Dispatch")
    begin
        MSDSDispatch.Reset();
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
    end;

    local procedure FindUpdateDispatch(DocumentEntryNo: Integer; var MSDSDispatch: Record "MSDS Dispatch")
    begin
        MSDSDispatch.Reset();
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", DocumentEntryNo);
        MSDSDispatch.FindFirst();
    end;

    local procedure CountSentLines(CustomerNo: Code[20]; DocumentEntryNo: Integer) SentLines: Integer
    var
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
    begin
        MSDSDispatch.SetRange("Customer No.", CustomerNo);
        MSDSDispatch.SetRange(Status, MSDSDispatch.Status::Sent);
        if MSDSDispatch.FindSet() then
            repeat
                MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
                MSDSDispatchLine.SetRange("Line Status", MSDSDispatchLine."Line Status"::Ready);
                MSDSDispatchLine.SetRange("MSDS Document Entry No.", DocumentEntryNo);
                SentLines += MSDSDispatchLine.Count();
            until MSDSDispatch.Next() = 0;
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
