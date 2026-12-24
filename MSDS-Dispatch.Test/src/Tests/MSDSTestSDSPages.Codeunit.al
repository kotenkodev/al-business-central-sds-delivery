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
        SelectedSDSNo: Code[20];
        SuggestedName: Text;
        SuggestedVersionNo: Text;

    [Test]
    [HandlerFunctions('LinkInItemSDSHandler,SDSListHandler')]
    procedure ItemCardLinksExistingSDSToThatItem()
    var
        Item: Record Item;
        OtherItem: Record Item;
        ItemSDS: Record "MSDS Item SDS";
    begin
        SelectedSDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.CreateItemOfSDS(OtherItem, SelectedSDSNo);
        MSDSTestLibrary.CreateMSDSItem(Item, true);

        OpenSDSFromItemCard(Item);

        Assert.IsTrue(ItemSDS.Get(Item."No.", SelectedSDSNo), 'The SDS must be linked to the item of the card.');
        Item.CalcFields("MSDS SDS Count");
        Assert.AreEqual(1, Item."MSDS SDS Count", 'The item card must count the SDS.');
    end;

    [Test]
    [HandlerFunctions('LinkLinkedInItemSDSHandler,SDSListHandler')]
    procedure LinkingAnSDSAgainChangesNothing()
    var
        Item: Record Item;
    begin
        SelectedSDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.CreateItemOfSDS(Item, SelectedSDSNo);

        OpenSDSFromItemCard(Item);

        Item.CalcFields("MSDS SDS Count");
        Assert.AreEqual(1, Item."MSDS SDS Count", 'The SDS must be linked once.');
    end;

    [Test]
    [HandlerFunctions('NewInItemSDSHandler,NewSDSDialogHandler')]
    procedure CancelledNewSDSForItemCreatesNothing()
    var
        Item: Record Item;
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        Item.Description := 'UV ink yellow';
        Item.Modify();

        OpenSDSFromItemCard(Item);

        Assert.AreEqual(Item.Description, SuggestedName, 'The dialog must suggest the name of the item.');
        Item.CalcFields("MSDS SDS Count");
        Assert.AreEqual(0, Item."MSDS SDS Count", 'Cancel must not create an SDS.');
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
    [HandlerFunctions('VersionDialogHandler')]
    procedure AddFileOnSDSCardSuggestsNextVersion()
    var
        SDS: Record "MSDS SDS";
        SDSVersion: Record "MSDS SDS Version";
        SDSCard: TestPage "MSDS SDS Card";
    begin
        SDS.Get(MSDSTestLibrary.CreateSDS());
        MSDSTestLibrary.CreateActiveVersion(SDS."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
        Commit();
        SDSCard.OpenEdit();
        SDSCard.GoToRecord(SDS);

        SDSCard.AddFile.Invoke();

        Assert.AreEqual('V2', SuggestedVersionNo, 'The dialog must suggest the next version of the language.');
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

    local procedure OpenSDSFromItemCard(Item: Record Item)
    var
        ItemCard: TestPage "Item Card";
    begin
        Commit();
        ItemCard.OpenView();
        ItemCard.GoToRecord(Item);
        ItemCard."MSDS Safety Data Sheets".Invoke();
        ItemCard.Close();
    end;

    [ModalPageHandler]
    procedure LinkInItemSDSHandler(var ItemSDSPage: TestPage "MSDS Item SDS")
    begin
        Assert.IsFalse(ItemSDSPage.First(), 'The page must not show the SDS of other items.');
        ItemSDSPage.LinkSDS.Invoke();
    end;

    [ModalPageHandler]
    procedure LinkLinkedInItemSDSHandler(var ItemSDSPage: TestPage "MSDS Item SDS")
    begin
        Assert.IsTrue(ItemSDSPage.First(), 'The page must show the SDS of the item.');
        ItemSDSPage.LinkSDS.Invoke();
    end;

    [ModalPageHandler]
    procedure NewInItemSDSHandler(var ItemSDSPage: TestPage "MSDS Item SDS")
    begin
        ItemSDSPage.NewSDS.Invoke();
    end;

    [ModalPageHandler]
    procedure SDSListHandler(var SDSList: TestPage "MSDS SDS List")
    begin
        SDSList.GoToKey(SelectedSDSNo);
        SDSList.OK().Invoke();
    end;

    [ModalPageHandler]
    procedure NewSDSDialogHandler(var AddFileDialog: TestPage "MSDS Add File Dialog")
    begin
        SuggestedName := AddFileDialog.NameField.Value();
        AddFileDialog.Cancel().Invoke();
    end;

    [ModalPageHandler]
    procedure VersionDialogHandler(var AddFileDialog: TestPage "MSDS Add File Dialog")
    begin
        AddFileDialog.LanguageCodeField.SetValue(MSDSTestLibrary.GetTestLanguageCode());
        SuggestedVersionNo := AddFileDialog.VersionNoField.Value();
        AddFileDialog.Cancel().Invoke();
    end;
}
