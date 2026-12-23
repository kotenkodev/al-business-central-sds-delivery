namespace SdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using SdsDispatch.Dispatch;
using SdsDispatch.Documents;
using System.Security.AccessControl;
using System.TestLibraries.Utilities;

codeunit 50556 "SDS Test Permissions"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure PostInvoiceWithoutSDSPermissions()
    var
        Item: Record Item;
        MetadataPermission: Record "Metadata Permission";
        SDSDispatch: Record "SDS Dispatch";
        SDSDocument: Record "SDS Document";
        SDSDispatchMgt: Codeunit "SDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);

        SDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        SDSDispatch.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDispatch, 1);

        MetadataPermission.SetRange("Role ID", 'SDS USER');
        MetadataPermission.SetRange("Object Type", MetadataPermission."Object Type"::"Table Data");
        MetadataPermission.SetRange("Object ID", Database::"SDS Dispatch");
        Assert.IsTrue(MetadataPermission.FindFirst(), 'SDS USER permission for SDS Dispatch must exist.');
        Assert.AreEqual(MetadataPermission."Insert Permission"::Yes, MetadataPermission."Insert Permission", 'SDS USER must allow Insert on SDS Dispatch.');
        Assert.AreEqual(MetadataPermission."Modify Permission"::Yes, MetadataPermission."Modify Permission", 'SDS USER must allow Modify on SDS Dispatch.');
    end;

    [Test]
    procedure ViewUserCannotChangeDocuments()
    var
        MetadataPermission: Record "Metadata Permission";
    begin
        MetadataPermission.SetRange("Role ID", 'SDS VIEW');
        MetadataPermission.SetRange("Object Type", MetadataPermission."Object Type"::"Table Data");
        MetadataPermission.SetRange("Object ID", Database::"SDS Document");
        Assert.IsTrue(MetadataPermission.FindFirst(), 'SDS VIEW permission for SDS Document must exist.');
        Assert.AreEqual(MetadataPermission."Read Permission"::Yes, MetadataPermission."Read Permission", 'SDS VIEW must allow Read on SDS Document.');
        Assert.AreEqual(MetadataPermission."Insert Permission"::" ", MetadataPermission."Insert Permission", 'SDS VIEW must not allow Insert on SDS Document.');
        Assert.AreEqual(MetadataPermission."Modify Permission"::" ", MetadataPermission."Modify Permission", 'SDS VIEW must not allow Modify on SDS Document.');
        Assert.AreEqual(MetadataPermission."Delete Permission"::" ", MetadataPermission."Delete Permission", 'SDS VIEW must not allow Delete on SDS Document.');
    end;
}
