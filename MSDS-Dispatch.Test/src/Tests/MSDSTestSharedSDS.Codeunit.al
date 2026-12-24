namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Senders;
using System.Email;
using System.TestLibraries.Utilities;

/// <summary>
/// One SDS for several items, and several SDS for one item.
/// </summary>
codeunit 50582 "MSDS Test Shared SDS"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure ItemsOfOneSDSGetOneVersion()
    var
        Customer: Record Customer;
        FirstItem: Record Item;
        SecondItem: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        SDSVersion: Record "MSDS SDS Version";
        EmailMessage: Codeunit "Email Message";
        MSDSSenderEmail: Codeunit "MSDS Sender Email";
    begin
        PrepareSharedSDS(Customer, FirstItem, SecondItem, SDSVersion);

        CreateInvoiceDispatch(Customer."No.", FirstItem."No.", SecondItem."No.", MSDSDispatch);

        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'The dispatch must be ready to send.');
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchLine.SetRange("SDS No.", SDSVersion."SDS No.");
        MSDSDispatchLine.SetRange("SDS Version Entry No.", SDSVersion."Entry No.");
        MSDSDispatchLine.SetRange("Line Status", MSDSDispatchLine."Line Status"::Ready);
        Assert.RecordCount(MSDSDispatchLine, 2);
        MSDSSenderEmail.CreateMessage(MSDSDispatch, EmailMessage);
        Assert.IsTrue(EmailMessage.Attachments_First(), 'The email must have the PDF.');
        Assert.AreEqual(0, EmailMessage.Attachments_Next(), 'Items of one SDS must share one PDF.');
    end;

    [Test]
    procedure SDSReceivedWithOneItemIsNotSentWithAnother()
    var
        Customer: Record Customer;
        FirstItem: Record Item;
        SecondItem: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion: Record "MSDS SDS Version";
        InvNo: Code[20];
    begin
        PrepareSharedSDS(Customer, FirstItem, SecondItem, SDSVersion);
        CreateInvoiceDispatch(Customer."No.", FirstItem."No.", FirstItem."No.", MSDSDispatch);
        SetSent(MSDSDispatch);

        InvNo := MSDSTestLibrary.CreatePostedInvoice(Customer."No.", SecondItem."No.", 1);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.Reset();
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure NewVersionSendsOneUpdateToBuyerOfSeveralItems()
    var
        Customer: Record Customer;
        SecondCustomer: Record Customer;
        FirstItem: Record Item;
        SecondItem: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        SDSVersion: Record "MSDS SDS Version";
        NewVersion: Record "MSDS SDS Version";
        MSDSEmailBuilder: Codeunit "MSDS Email Builder";
        Body: Text;
        Subject: Text;
    begin
        PrepareSharedSDS(Customer, FirstItem, SecondItem, SDSVersion);
        MSDSTestLibrary.CreateCustomer(SecondCustomer, true, 'second@example.com', Customer."Country/Region Code");
        MSDSTestLibrary.CreatePostedInvoice(Customer."No.", FirstItem."No.", 2);
        MSDSTestLibrary.CreatePostedInvoice(Customer."No.", SecondItem."No.", 1);
        MSDSTestLibrary.CreatePostedInvoice(SecondCustomer."No.", SecondItem."No.", 1);

        MSDSTestLibrary.CreateActiveVersion(SDSVersion."SDS No.", SDSVersion."Language Code", 'V2', NewVersion);

        FindUpdateDispatches(NewVersion, SecondCustomer."No.", MSDSDispatch);
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(SecondItem."No.", MSDSDispatchLine."Item No.", 'The update must list only the items that the customer bought.');

        FindUpdateDispatches(NewVersion, Customer."No.", MSDSDispatch);
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 2);
        MSDSEmailBuilder.Build(MSDSDispatch, Subject, Body);
        Assert.IsTrue(Subject.Contains(SDSVersion."SDS No."), 'The subject of an update for several items must name the SDS.');
        Assert.IsTrue(Body.Contains(FirstItem."No.") and Body.Contains(SecondItem."No."), 'The email must list both items.');
    end;

    [Test]
    procedure ItemWithTwoSDSGetsBoth()
    var
        Customer: Record Customer;
        Item: Record Item;
        OtherItem: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        SDSVersion: Record "MSDS SDS Version";
        SecondVersion: Record "MSDS SDS Version";
        SecondSDSNo: Code[20];
    begin
        PrepareSharedSDS(Customer, Item, OtherItem, SDSVersion);
        SecondSDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.LinkItem(Item."No.", SecondSDSNo);

        CreateInvoiceDispatch(Customer."No.", Item."No.", Item."No.", MSDSDispatch);
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'Both SDS are needed.');
        Assert.IsTrue(MSDSDispatch."Error Text".Contains(SecondSDSNo), 'The error must name the SDS without an active version.');
        Assert.IsFalse(MSDSDispatch."Error Text".Contains(SDSVersion."SDS No."), 'The error must not name the SDS that is active.');

        MSDSTestLibrary.CreateActiveVersion(SecondSDSNo, SDSVersion."Language Code", 'V1', SecondVersion);

        MSDSDispatch.Get(MSDSDispatch."Entry No.");
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'Activation of the missing SDS must retry the dispatch.');
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchLine.SetRange("Line Status", MSDSDispatchLine."Line Status"::Ready);
        Assert.RecordCount(MSDSDispatchLine, 2);
    end;

    [Test]
    procedure UpdateOfOneSDSLeavesOutTheOtherSDSOfTheItem()
    var
        Customer: Record Customer;
        Item: Record Item;
        OtherItem: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        SDSVersion: Record "MSDS SDS Version";
        SecondVersion: Record "MSDS SDS Version";
        NewVersion: Record "MSDS SDS Version";
        SecondSDSNo: Code[20];
    begin
        PrepareSharedSDS(Customer, Item, OtherItem, SDSVersion);
        SecondSDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.LinkItem(Item."No.", SecondSDSNo);
        MSDSTestLibrary.CreateActiveVersion(SecondSDSNo, SDSVersion."Language Code", 'V1', SecondVersion);
        MSDSTestLibrary.CreatePostedInvoice(Customer."No.", Item."No.", 1);
        MSDSTestLibrary.CreateActiveVersion(SDSVersion."SDS No.", SDSVersion."Language Code", 'V2', NewVersion);
        FindUpdateDispatches(NewVersion, Customer."No.", MSDSDispatch);
        MSDSDispatch.FindFirst();

        Assert.IsTrue(MSDSDispatchMgt.RefreshBeforeSending(MSDSDispatch), 'The update must be sent.');

        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(NewVersion."Entry No.", MSDSDispatchLine."SDS Version Entry No.", 'An update must send only the SDS that changed.');
    end;

    [Test]
    procedure LinkingActiveSDSRetriesFailedDispatchButSendsNoUpdate()
    var
        Customer: Record Customer;
        Item: Record Item;
        OtherItem: Record Item;
        NewItem: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        SDSVersion: Record "MSDS SDS Version";
    begin
        PrepareSharedSDS(Customer, Item, OtherItem, SDSVersion);
        MSDSTestLibrary.CreateMSDSItem(NewItem, true);
        CreateInvoiceDispatch(Customer."No.", NewItem."No.", NewItem."No.", MSDSDispatch);
        Assert.IsTrue(MSDSDispatch."Error Text".Contains('Items without an SDS: ' + NewItem."No."), 'The error must name the item without an SDS.');

        MSDSTestLibrary.LinkItem(NewItem."No.", SDSVersion."SDS No.");

        MSDSDispatch.Get(MSDSDispatch."Entry No.");
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'The link must retry the dispatch.');
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual(SDSVersion."Entry No.", MSDSDispatchLine."SDS Version Entry No.", 'The line must have the version of the new SDS.');
        FindUpdateDispatches(SDSVersion, Customer."No.", MSDSDispatch);
        Assert.RecordIsEmpty(MSDSDispatch);
    end;

    [Test]
    procedure RemovingMissingSDSRetriesFailedDispatch()
    var
        Customer: Record Customer;
        Item: Record Item;
        OtherItem: Record Item;
        ItemSDS: Record "MSDS Item SDS";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        SDSVersion: Record "MSDS SDS Version";
        WrongSDSNo: Code[20];
    begin
        PrepareSharedSDS(Customer, Item, OtherItem, SDSVersion);
        WrongSDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.LinkItem(Item."No.", WrongSDSNo);
        CreateInvoiceDispatch(Customer."No.", Item."No.", Item."No.", MSDSDispatch);
        Assert.AreEqual(MSDSDispatch.Status::Failed, MSDSDispatch.Status, 'The wrong SDS has no active version.');

        ItemSDS.Get(Item."No.", WrongSDSNo);
        ItemSDS.Delete(true);

        MSDSDispatch.Get(MSDSDispatch."Entry No.");
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'Without the wrong SDS nothing is missing.');
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
    end;

    [Test]
    procedure ManualDispatchOfSharedSDSNamesTheSDS()
    var
        Customer: Record Customer;
        FirstItem: Record Item;
        SecondItem: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        SDS: Record "MSDS SDS";
        SDSVersion: Record "MSDS SDS Version";
        MSDSEmailBuilder: Codeunit "MSDS Email Builder";
        Body: Text;
        Subject: Text;
    begin
        PrepareSharedSDS(Customer, FirstItem, SecondItem, SDSVersion);
        SDSVersion.SetRecFilter();

        MSDSDispatch.Get(MSDSDispatchMgt.CreateManualDispatch(Customer."No.", Customer."E-Mail", SDSVersion));

        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual('', MSDSDispatchLine."Item No.", 'No single item can be named.');
        SDS.Get(SDSVersion."SDS No.");
        MSDSEmailBuilder.Build(MSDSDispatch, Subject, Body);
        Assert.IsTrue(Body.Contains('<td>' + SDS.Name + '</td>'), 'The email must name the SDS.');
        Assert.IsTrue(MSDSDispatchMgt.RefreshBeforeSending(MSDSDispatch), 'The dispatch must be sent without an item.');
    end;

    [Test]
    procedure SDSGetsNextNumber()
    var
        FirstSDS: Record "MSDS SDS";
        SecondSDS: Record "MSDS SDS";
    begin
        FirstSDS.Insert(true);
        SecondSDS.Insert(true);

        Assert.AreEqual(1, StrPos(FirstSDS."No.", 'SDS-'), 'A blank number must be filled in.');
        Assert.AreEqual(IncStr(FirstSDS."No."), SecondSDS."No.", 'The next SDS must get the next number.');
    end;

    [Test]
    procedure SDSWithSentVersionCannotBeDeleted()
    var
        Customer: Record Customer;
        FirstItem: Record Item;
        SecondItem: Record Item;
        SDS: Record "MSDS SDS";
        SDSVersion: Record "MSDS SDS Version";
    begin
        PrepareSharedSDS(Customer, FirstItem, SecondItem, SDSVersion);
        SDS.Get(SDSVersion."SDS No.");

        asserterror SDS.Delete(true);

        Assert.ExpectedError('versions that were activated');
    end;

    [Test]
    procedure DeletingSDSRemovesDraftsAndLinks()
    var
        Item: Record Item;
        ItemSDS: Record "MSDS Item SDS";
        SDS: Record "MSDS SDS";
        SDSVersion: Record "MSDS SDS Version";
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        SDS.Get(SDSVersion."SDS No.");

        SDS.Delete(true);

        SDSVersion.SetRange("SDS No.", SDS."No.");
        Assert.RecordIsEmpty(SDSVersion);
        ItemSDS.SetRange("SDS No.", SDS."No.");
        Assert.RecordIsEmpty(ItemSDS);
    end;

    local procedure PrepareSharedSDS(var Customer: Record Customer; var FirstItem: Record Item; var SecondItem: Record Item; var SDSVersion: Record "MSDS SDS Version")
    var
        LanguageCode: Code[10];
        SDSNo: Code[20];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LanguageCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(LanguageCode));
        SDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.CreateItemOfSDS(FirstItem, SDSNo);
        MSDSTestLibrary.CreateItemOfSDS(SecondItem, SDSNo);
        MSDSTestLibrary.CreateActiveVersion(SDSNo, LanguageCode, 'V1', SDSVersion);
    end;

    local procedure CreateInvoiceDispatch(CustomerNo: Code[20]; FirstItemNo: Code[20]; SecondItemNo: Code[20]; var MSDSDispatch: Record "MSDS Dispatch")
    var
        SalesInvoiceLine: Record "Sales Invoice Line";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.CreatePostedInvoice(CustomerNo, FirstItemNo, 2);
        SalesInvoiceLine.Get(InvNo, 20000);
        SalesInvoiceLine."No." := SecondItemNo;
        SalesInvoiceLine.Modify();
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        MSDSDispatch.Reset();
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
    end;

    local procedure SetSent(var MSDSDispatch: Record "MSDS Dispatch")
    begin
        MSDSDispatch.Status := MSDSDispatch.Status::Sent;
        MSDSDispatch.Modify();
    end;

    local procedure FindUpdateDispatches(SDSVersion: Record "MSDS SDS Version"; CustomerNo: Code[20]; var MSDSDispatch: Record "MSDS Dispatch")
    begin
        MSDSDispatch.Reset();
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.SetRange("Trigger Document Entry No.", SDSVersion."Entry No.");
        MSDSDispatch.SetRange("Customer No.", CustomerNo);
    end;
}
