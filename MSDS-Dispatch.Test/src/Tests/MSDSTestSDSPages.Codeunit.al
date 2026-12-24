namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50565 "MSDS Test SDS Pages"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure ItemCardLinksSDSToThatItem()
    var
        Item: Record Item;
        OtherItem: Record Item;
        ItemSDS: Record "MSDS Item SDS";
        ItemCard: TestPage "Item Card";
        ItemSDSPage: TestPage "MSDS Item SDS";
        SDSNo: Code[20];
    begin
        SDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.CreateItemOfSDS(OtherItem, SDSNo);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        ItemCard.OpenView();
        ItemCard.GoToRecord(Item);
        ItemSDSPage.Trap();
        ItemCard."MSDS Safety Data Sheets".Invoke();
        Assert.IsFalse(ItemSDSPage.First(), 'The page must not show the SDS of other items.');

        ItemSDSPage.New();
        ItemSDSPage."SDS No.".SetValue(SDSNo);
        ItemSDSPage.Close();

        Assert.IsTrue(ItemSDS.Get(Item."No.", SDSNo), 'The SDS must be linked to the item of the card.');
        Item.CalcFields("MSDS SDS Count");
        Assert.AreEqual(1, Item."MSDS SDS Count", 'The item card must count the SDS.');
    end;

    [Test]
    procedure NewSDSForItemNeedsNoTyping()
    var
        Item: Record Item;
        ItemSDS: Record "MSDS Item SDS";
        ItemCard: TestPage "Item Card";
        ItemSDSPage: TestPage "MSDS Item SDS";
        SDSCard: TestPage "MSDS SDS Card";
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        Item.Description := 'UV ink yellow';
        Item.Modify();
        ItemCard.OpenView();
        ItemCard.GoToRecord(Item);
        ItemSDSPage.Trap();
        ItemCard."MSDS Safety Data Sheets".Invoke();
        SDSCard.Trap();

        ItemSDSPage.NewSDS.Invoke();

        SDSCard.Name.AssertEquals(Item.Description);
        ItemSDS.SetRange("Item No.", Item."No.");
        ItemSDS.FindFirst();
        SDSCard."No.".AssertEquals(ItemSDS."SDS No.");
    end;

    [Test]
    procedure VersionListFixedToSDSLocksSDSNo()
    var
        SDSVersionList: Page "MSDS SDS Version List";
        SDSVersionListTest: TestPage "MSDS SDS Version List";
        SDSNo: Code[20];
    begin
        SDSNo := MSDSTestLibrary.CreateSDS();
        SDSVersionList.SetSDSNo(SDSNo);
        SDSVersionListTest.Trap();
        SDSVersionList.Run();

        SDSVersionListTest.New();

        Assert.AreEqual(SDSNo, SDSVersionListTest."SDS No.".Value(), 'A new version must belong to the SDS.');
        Assert.IsFalse(SDSVersionListTest."SDS No.".Editable(), 'SDS No. must be fixed.');
    end;

    [Test]
    procedure NewVersionActionOpensDraftOfTheSDS()
    var
        SDS: Record "MSDS SDS";
        SDSCard: TestPage "MSDS SDS Card";
        SDSVersionCard: TestPage "MSDS SDS Version Card";
    begin
        SDS.Get(MSDSTestLibrary.CreateSDS());
        SDSCard.OpenEdit();
        SDSCard.GoToRecord(SDS);
        SDSVersionCard.Trap();

        SDSCard.NewVersion.Invoke();

        Assert.AreEqual(SDS."No.", SDSVersionCard."SDS No.".Value(), 'The new version must belong to the SDS of the card.');
        Assert.AreEqual('Draft', SDSVersionCard.Status.Value(), 'The new version must be a draft.');
        SDSVersionCard.Close();
        Assert.IsTrue(SDSCard.Versions.First(), 'The card must list the new version.');
    end;

    [Test]
    procedure VersionCardOpenedDirectlyHasEditableSDS()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        SDSVersionCard: TestPage "MSDS SDS Version Card";
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);

        SDSVersionCard.OpenEdit();
        SDSVersionCard.GoToRecord(SDSVersion);

        Assert.IsTrue(SDSVersionCard."SDS No.".Editable(), 'SDS No. must stay editable on a draft.');
    end;
}
