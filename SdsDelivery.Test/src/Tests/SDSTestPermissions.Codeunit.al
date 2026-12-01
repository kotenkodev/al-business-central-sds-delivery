namespace SdsDelivery.Test.Tests;

using Microsoft.Inventory.Item;
using SdsDelivery.Delivery;
using SdsDelivery.Documents;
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
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDeliveryMgt: Codeunit "SDS Delivery Mgt";
        InvNo: Code[20];
    begin
        InvNo := SDSTestLibrary.PrepareDeliveryScenario(true, 'customer@example.com', true, true, 1, Item, SDSDocument);

        SDSDeliveryMgt.CreateInvoiceDelivery(InvNo);

        SDSDelivery.SetRange("Sales Invoice No.", InvNo);
        Assert.RecordCount(SDSDelivery, 1);

        MetadataPermission.SetRange("Role ID", 'SDS USER');
        MetadataPermission.SetRange("Object Type", MetadataPermission."Object Type"::"Table Data");
        MetadataPermission.SetRange("Object ID", Database::"SDS Delivery");
        Assert.IsTrue(MetadataPermission.FindFirst(), 'SDS USER permission for SDS Delivery must exist.');
        Assert.AreEqual(MetadataPermission."Insert Permission"::Yes, MetadataPermission."Insert Permission", 'SDS USER must allow Insert on SDS Delivery.');
        Assert.AreEqual(MetadataPermission."Modify Permission"::Yes, MetadataPermission."Modify Permission", 'SDS USER must allow Modify on SDS Delivery.');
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
