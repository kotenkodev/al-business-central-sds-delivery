namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.Security.AccessControl;
using System.TestLibraries.Utilities;

codeunit 50556 "MSDS Test Permissions"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure PostInvoiceWithoutMSDSPermissions()
    var
        Item: Record Item;
        MetadataPermission: Record "Metadata Permission";
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(MSDSDispatch, 1);

        MetadataPermission.SetRange("Role ID", 'MSDS USER');
        MetadataPermission.SetRange("Object Type", MetadataPermission."Object Type"::"Table Data");
        MetadataPermission.SetRange("Object ID", Database::"MSDS Dispatch");
        Assert.IsTrue(MetadataPermission.FindFirst(), 'MSDS USER permission for MSDS Dispatch must exist.');
        Assert.AreEqual(MetadataPermission."Insert Permission"::Yes, MetadataPermission."Insert Permission", 'MSDS USER must allow Insert on MSDS Dispatch.');
        Assert.AreEqual(MetadataPermission."Modify Permission"::Yes, MetadataPermission."Modify Permission", 'MSDS USER must allow Modify on MSDS Dispatch.');
    end;

    [Test]
    procedure ViewUserCannotChangeDocuments()
    var
        MetadataPermission: Record "Metadata Permission";
    begin
        MetadataPermission.SetRange("Role ID", 'MSDS VIEW');
        MetadataPermission.SetRange("Object Type", MetadataPermission."Object Type"::"Table Data");
        MetadataPermission.SetRange("Object ID", Database::"MSDS Document");
        Assert.IsTrue(MetadataPermission.FindFirst(), 'MSDS VIEW permission for MSDS Document must exist.');
        Assert.AreEqual(MetadataPermission."Read Permission"::Yes, MetadataPermission."Read Permission", 'MSDS VIEW must allow Read on MSDS Document.');
        Assert.AreEqual(MetadataPermission."Insert Permission"::" ", MetadataPermission."Insert Permission", 'MSDS VIEW must not allow Insert on MSDS Document.');
        Assert.AreEqual(MetadataPermission."Modify Permission"::" ", MetadataPermission."Modify Permission", 'MSDS VIEW must not allow Modify on MSDS Document.');
        Assert.AreEqual(MetadataPermission."Delete Permission"::" ", MetadataPermission."Delete Permission", 'MSDS VIEW must not allow Delete on MSDS Document.');
    end;
}
