namespace MsdsDispatch.Test.Tests;

using Microsoft.Finance.RoleCenters;
using Microsoft.Inventory.Item;
using Microsoft.Sales.History;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Setup;
using System.Security.AccessControl;
using System.TestLibraries.Security.AccessControl;
using System.TestLibraries.Utilities;

codeunit 50556 "MSDS Test Permissions"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";
        PermissionsMock: Codeunit "Permissions Mock";

    [Test]
    procedure PostInvoiceWithoutMSDSPermissions()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion: Record "MSDS SDS Version";
        MSDSSalesSubscribers: Codeunit "MSDS Sales Subscribers";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSVersion);

        StartAsSalesUser();
        MSDSSalesSubscribers.HandleAfterPostSalesDoc(InvNo, false);
        PermissionsMock.Stop();

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'A user without an MSDS permission set must create a dispatch that can be sent.');
    end;

    [Test]
    procedure SalesUserCannotReadDispatches()
    var
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion: Record "MSDS SDS Version";
        CanReadDispatches: Boolean;
        CanReadDocuments: Boolean;
    begin
        StartAsSalesUser();
        CanReadDispatches := MSDSDispatch.ReadPermission();
        CanReadDocuments := SDSVersion.ReadPermission();
        PermissionsMock.Stop();

        Assert.IsFalse(CanReadDispatches, 'Posting must not give access to the dispatches.');
        Assert.IsFalse(CanReadDocuments, 'Posting must not give access to the documents.');
    end;

    [Test]
    procedure ItemCardOpensWithoutMSDSPermissions()
    var
        Item: Record Item;
        ItemCard: TestPage "Item Card";
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);

        StartAsSalesUser();
        ItemCard.OpenView();
        ItemCard.GoToRecord(Item);
        ItemCard."MSDS SDS State".AssertEquals('No SDS');
        ItemCard.Close();
        PermissionsMock.Stop();
    end;

    [Test]
    procedure RoleCenterOpensWithoutMSDSPermissions()
    var
        BusinessManagerRoleCenter: TestPage "Business Manager Role Center";
        QueuedText: Text;
        TilesError: Text;
    begin
        StartAsSalesUser();
        BusinessManagerRoleCenter.OpenView();
        asserterror QueuedText := BusinessManagerRoleCenter.MSDSActivities."Queued Dispatches".Value();
        TilesError := GetLastErrorText();
        BusinessManagerRoleCenter.Close();
        PermissionsMock.Stop();

        Assert.IsTrue(TilesError.Contains('was not found on the page'), 'Business Central must leave out the MSDS tiles: ' + TilesError + QueuedText);
    end;

    [Test]
    procedure ViewUserSeesTiles()
    var
        BusinessManagerRoleCenter: TestPage "Business Manager Role Center";
        QueuedText: Text;
    begin
        StartAsSalesUser();
        PermissionsMock.Assign('MSDS VIEW');
        BusinessManagerRoleCenter.OpenView();
        QueuedText := BusinessManagerRoleCenter.MSDSActivities."Queued Dispatches".Value();
        BusinessManagerRoleCenter.Close();
        PermissionsMock.Stop();

        Assert.AreNotEqual('', QueuedText, 'MSDS VIEW must be enough for the tiles.');
    end;

    [Test]
    procedure ViewUserCannotChangeDocuments()
    var
        MetadataPermission: Record "Metadata Permission";
    begin
        MetadataPermission.SetRange("Role ID", 'MSDS VIEW');
        MetadataPermission.SetRange("Object Type", MetadataPermission."Object Type"::"Table Data");
        MetadataPermission.SetRange("Object ID", Database::"MSDS SDS Version");
        Assert.IsTrue(MetadataPermission.FindFirst(), 'MSDS VIEW permission for SDS versions must exist.');
        Assert.AreEqual(MetadataPermission."Read Permission"::Yes, MetadataPermission."Read Permission", 'MSDS VIEW must allow Read on SDS versions.');
        Assert.AreEqual(MetadataPermission."Insert Permission"::" ", MetadataPermission."Insert Permission", 'MSDS VIEW must not allow Insert on SDS versions.');
        Assert.AreEqual(MetadataPermission."Modify Permission"::" ", MetadataPermission."Modify Permission", 'MSDS VIEW must not allow Modify on SDS versions.');
        Assert.AreEqual(MetadataPermission."Delete Permission"::" ", MetadataPermission."Delete Permission", 'MSDS VIEW must not allow Delete on SDS versions.');
    end;

    [Test]
    procedure ViewUserCannotRetryOrSend()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        MSDSDispatchProcessor: Codeunit "MSDS Dispatch Processor";
        InvNo: Code[20];
        QueuedCount: Integer;
        FailedCount: Integer;
        RetryError: Text;
        SendError: Text;
        SendNowError: Text;
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSVersion);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        SDSVersion.SetRecFilter();
        Commit();

        StartAsSalesUser();
        PermissionsMock.Assign('MSDS VIEW');
        asserterror MSDSDispatchMgt.RetryDispatches(MSDSDispatch, QueuedCount, FailedCount);
        RetryError := GetLastErrorText();
        asserterror MSDSDispatchMgt.CreateManualDispatch(MSDSDispatch."Customer No.", 'customer@example.com', SDSVersion);
        SendError := GetLastErrorText();
        asserterror MSDSDispatchProcessor.SendNow(MSDSDispatch);
        SendNowError := GetLastErrorText();
        PermissionsMock.Stop();

        Assert.IsTrue(RetryError.Contains('permission'), 'Retry must be refused: ' + RetryError);
        Assert.IsTrue(SendError.Contains('permission'), 'Sending by hand must be refused: ' + SendError);
        Assert.IsTrue(SendNowError.Contains('permission'), 'Send Now must be refused: ' + SendNowError);
        MSDSDispatch.Reset();
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(MSDSDispatch.Status::Queued, MSDSDispatch.Status, 'The dispatch must stay as it was.');
    end;

    [Test]
    procedure MSDSUserCanSendByHand()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion: Record "MSDS SDS Version";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
        EntryNo: Integer;
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSVersion);
        SalesInvoiceHeader.Get(InvNo);
        SDSVersion.SetRecFilter();

        StartAsSalesUser();
        PermissionsMock.Assign('MSDS USER');
        EntryNo := MSDSDispatchMgt.CreateManualDispatch(SalesInvoiceHeader."Sell-to Customer No.", 'customer@example.com', SDSVersion);
        PermissionsMock.Stop();

        Assert.IsTrue(MSDSDispatch.Get(EntryNo), 'MSDS USER must be able to send by hand.');
        MSDSDispatch.Delete(true);
    end;

    [Test]
    procedure MSDSUserCanRetry()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        SDSVersion: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
        QueuedCount: Integer;
        FailedCount: Integer;
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSVersion);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        MSDSDispatch.Status := MSDSDispatch.Status::Failed;
        MSDSDispatch.Modify();

        StartAsSalesUser();
        PermissionsMock.Assign('MSDS USER');
        MSDSDispatchMgt.RetryDispatches(MSDSDispatch, QueuedCount, FailedCount);
        PermissionsMock.Stop();

        Assert.AreEqual(1, QueuedCount, 'MSDS USER must be able to retry a failed dispatch.');
    end;

    [Test]
    procedure MSDSUserCanRetryAfterSDSOfItemChanged()
    var
        Item: Record Item;
        ItemSDS: Record "MSDS Item SDS";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        SDSVersion: Record "MSDS SDS Version";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
        SDSNo: Code[20];
        QueuedCount: Integer;
        FailedCount: Integer;
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, false, 1, Item, SDSVersion);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
        SDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.CreateActiveVersion(SDSNo, MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
        // Without the trigger the link does not retry the dispatch itself.
        ItemSDS."Item No." := Item."No.";
        ItemSDS."SDS No." := SDSNo;
        ItemSDS.Insert(false);
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);

        StartAsSalesUser();
        PermissionsMock.Assign('MSDS USER');
        MSDSDispatchMgt.RetryDispatches(MSDSDispatch, QueuedCount, FailedCount);
        PermissionsMock.Stop();

        Assert.AreEqual(1, QueuedCount, 'MSDS USER must be able to replace the lines of the dispatch.');
        MSDSDispatch.Reset();
        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        Assert.RecordCount(MSDSDispatchLine, 1);
    end;

    [Test]
    procedure DelegatedUserCannotStartJobs()
    var
        MSDSInstall: Codeunit "MSDS Install";
    begin
        asserterror MSDSInstall.CheckCanStartJobs(true);
        Assert.ExpectedError('delegated access (GDAP)');
        MSDSInstall.CheckCanStartJobs(false);
    end;

    // The sets of a salesperson who posts, without any MSDS set. MSDS TEST RUN only lets the test itself run.
    local procedure StartAsSalesUser()
    begin
        PermissionsMock.Stop();
        PermissionsMock.Start();
        PermissionsMock.SetExactPermissionSet('MSDS TEST RUN');
        PermissionsMock.Assign('D365 SALES');
        PermissionsMock.Assign('D365 ACC. RECEIVABLE');
    end;
}
