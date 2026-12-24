namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50565 "MSDS Test SDS Pages"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";
        SelectedSDSNo: Code[20];
        SuggestedLanguageCode: Text;
        SuggestedName: Text;
        SuggestedVersionNo: Text;
        TwoLanguagesTok: Label '%1, %2', Locked = true;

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
    procedure ItemCardShowsWhatIsMissing()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        SDSNo: Code[20];
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, false);
        AssertItemCardState(Item, 'Not required');

        MSDSTestLibrary.CreateMSDSItem(Item, true);
        AssertItemCardState(Item, 'No SDS');

        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        SDSNo := SDSVersion."SDS No.";
        AssertItemCardState(Item, 'Not active: ' + SDSNo);
    end;

    [Test]
    procedure ItemCardShowsOnlyLanguagesOfAllItsSDS()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        FirstSDSNo: Code[20];
        SecondSDSNo: Code[20];
    begin
        FirstSDSNo := MSDSTestLibrary.CreateSDS();
        SecondSDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.CreateItemOfSDS(Item, FirstSDSNo);
        MSDSTestLibrary.LinkItem(Item."No.", SecondSDSNo);
        MSDSTestLibrary.CreateActiveVersion(FirstSDSNo, MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
        AssertItemCardState(Item, 'Not active: ' + SecondSDSNo);

        MSDSTestLibrary.CreateActiveVersion(SecondSDSNo, MSDSTestLibrary.GetTestLanguageCode('MSDSU'), 'V1', SDSVersion);
        AssertItemCardState(Item, 'No common language');

        MSDSTestLibrary.CreateActiveVersion(FirstSDSNo, MSDSTestLibrary.GetTestLanguageCode('MSDSU'), 'V1', SDSVersion);
        AssertItemCardState(Item, 'MSDSU');
    end;

    [Test]
    procedure VersionPastItsValidityIsNotReadyOnItemCard()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        SDSNo: Code[20];
    begin
        SDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.CreateItemOfSDS(Item, SDSNo);
        MSDSTestLibrary.CreateActiveVersion(SDSNo, MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
        // The daily expiry check has not changed the status yet.
        SDSVersion."Valid Until" := Today() - 1;
        SDSVersion.Modify();

        AssertItemCardState(Item, 'Not active: ' + SDSNo);
    end;

    [Test]
    [HandlerFunctions('LinkInItemSDSHandler,SDSListHandler')]
    procedure ItemCardStateFollowsChangesOnTheCard()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        ItemCard: TestPage "Item Card";
    begin
        SelectedSDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.CreateActiveVersion(SelectedSDSNo, MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
        MSDSTestLibrary.CreateMSDSItem(Item, false);
        Commit();
        ItemCard.OpenEdit();
        ItemCard.GoToRecord(Item);

        ItemCard."MSDS Required".SetValue(true);
        ItemCard."MSDS SDS State".AssertEquals('No SDS');
        ItemCard."MSDS SDS State".DrillDown();

        ItemCard."MSDS SDS State".AssertEquals(SDSVersion."Language Code");
    end;

    [Test]
    procedure SDSListShowsLanguagesAndStatus()
    var
        Item: Record Item;
        SDSVersion: Record "MSDS SDS Version";
        SDSList: TestPage "MSDS SDS List";
        FirstLanguageCode: Code[10];
        SecondLanguageCode: Code[10];
        DraftSDSNo: Code[20];
        EmptySDSNo: Code[20];
        SDSNo: Code[20];
    begin
        FirstLanguageCode := MSDSTestLibrary.GetTestLanguageCode();
        SecondLanguageCode := MSDSTestLibrary.GetTestLanguageCode('MSDSU');
        SDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.CreateActiveVersion(SDSNo, SecondLanguageCode, 'V1', SDSVersion);
        MSDSTestLibrary.CreateActiveVersion(SDSNo, FirstLanguageCode, 'V1', SDSVersion);
        MSDSTestLibrary.CreateActiveVersion(SDSNo, FirstLanguageCode, 'V2', SDSVersion);
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateDocument(Item."No.", FirstLanguageCode, SDSVersion);
        DraftSDSNo := SDSVersion."SDS No.";
        EmptySDSNo := MSDSTestLibrary.CreateSDS();

        SDSList.OpenView();

        SDSList.GoToKey(SDSNo);
        Assert.AreEqual(StrSubstNo(TwoLanguagesTok, FirstLanguageCode, SecondLanguageCode), SDSList.LanguagesField.Value(), 'Each language must be listed once.');
        SDSList.StatusField.AssertEquals(SDSVersion.Status::Active);
        SDSList.GoToKey(DraftSDSNo);
        SDSList.LanguagesField.AssertEquals('');
        SDSList.StatusField.AssertEquals(SDSVersion.Status::Draft);
        SDSList."Draft Versions".AssertEquals(1);
        SDSList.GoToKey(EmptySDSNo);
        SDSList.StatusField.AssertEquals('No Versions');
    end;

    [Test]
    procedure SDSListShowsExpiredBeforeActive()
    var
        SDSVersion: Record "MSDS SDS Version";
        SDSList: TestPage "MSDS SDS List";
        SDSNo: Code[20];
    begin
        SDSNo := MSDSTestLibrary.CreateSDS();
        MSDSTestLibrary.CreateActiveVersion(SDSNo, MSDSTestLibrary.GetTestLanguageCode('MSDSU'), 'V1', SDSVersion);
        MSDSTestLibrary.CreateActiveVersion(SDSNo, MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
        SDSVersion.Status := SDSVersion.Status::Expired;
        SDSVersion.Modify();

        SDSList.OpenView();
        SDSList.GoToKey(SDSNo);

        SDSList.StatusField.AssertEquals(SDSVersion.Status::Expired);
        SDSList.LanguagesField.AssertEquals('MSDSU');
    end;

    [Test]
    procedure SDSCardShowsReplacedVersionsOnlyInHistory()
    var
        SDS: Record "MSDS SDS";
        SDSVersion: Record "MSDS SDS Version";
        SDSCard: TestPage "MSDS SDS Card";
    begin
        SDS.Get(MSDSTestLibrary.CreateSDS());
        MSDSTestLibrary.CreateActiveVersion(SDS."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
        MSDSTestLibrary.CreateActiveVersion(SDS."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V2', SDSVersion);
        SDSCard.OpenEdit();
        SDSCard.GoToRecord(SDS);

        Assert.IsTrue(SDSCard.Versions.First(), 'The card must show the active version.');
        SDSCard.Versions."Version No.".AssertEquals('V2');
        Assert.IsFalse(SDSCard.Versions.Next(), 'The replaced version must be hidden.');

        SDSCard.ShowHistory.Invoke();
        SDSCard.Versions.First();
        Assert.IsTrue(SDSCard.Versions.Next(), 'The history must show the replaced version.');
        SDSCard.Versions."Version No.".AssertEquals('V1');
        Assert.IsFalse(SDSCard.Versions.Activate.Enabled(), 'A replaced version cannot be activated.');
        Assert.IsFalse(SDSCard.Versions.SendToCustomer.Enabled(), 'A replaced version cannot be sent.');

        SDSCard.HideHistory.Invoke();
        SDSCard.Versions.First();
        Assert.IsFalse(SDSCard.Versions.Next(), 'The replaced version must be hidden again.');
    end;

    [Test]
    procedure DraftIsActivatedFromItsRowOnSDSCard()
    var
        Item: Record Item;
        SDS: Record "MSDS SDS";
        SDSVersion: Record "MSDS SDS Version";
        SDSCard: TestPage "MSDS SDS Card";
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), SDSVersion);
        SDS.Get(SDSVersion."SDS No.");
        SDSCard.OpenEdit();
        SDSCard.GoToRecord(SDS);
        SDSCard.Versions.First();
        Assert.IsFalse(SDSCard.Versions.SendToCustomer.Enabled(), 'A draft cannot be sent.');

        SDSCard.Versions.Activate.Invoke();

        SDSVersion.Get(SDSVersion."Entry No.");
        Assert.AreEqual(SDSVersion.Status::Active, SDSVersion.Status, 'The version must be active.');
    end;

    [Test]
    [HandlerFunctions('RowDialogHandler')]
    procedure NewVersionOnRowSuggestsLanguageAndVersion()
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
        SDSCard.Versions.First();

        SDSCard.Versions.NewVersion.Invoke();

        Assert.AreEqual(SDSVersion."Language Code", SuggestedLanguageCode, 'The dialog must have the language of the row.');
        Assert.AreEqual('V2', SuggestedVersionNo, 'The dialog must have the next version.');
    end;

    [Test]
    [HandlerFunctions('SendDialogHandler')]
    procedure ActiveVersionIsSentFromItsRow()
    var
        SDS: Record "MSDS SDS";
        SDSVersion: Record "MSDS SDS Version";
        SDSCard: TestPage "MSDS SDS Card";
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        SDS.Get(MSDSTestLibrary.CreateSDS());
        MSDSTestLibrary.CreateActiveVersion(SDS."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion);
        Commit();
        SDSCard.OpenEdit();
        SDSCard.GoToRecord(SDS);
        SDSCard.Versions.First();

        SDSCard.Versions.SendToCustomer.Invoke();

        Assert.AreEqual(SDSVersion."Language Code", SuggestedLanguageCode, 'The send dialog must have the language of the row.');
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

    local procedure AssertItemCardState(Item: Record Item; ExpectedState: Text)
    var
        ItemCard: TestPage "Item Card";
    begin
        ItemCard.OpenView();
        ItemCard.GoToRecord(Item);
        ItemCard."MSDS SDS State".AssertEquals(ExpectedState);
        ItemCard.Close();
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

    [ModalPageHandler]
    procedure RowDialogHandler(var AddFileDialog: TestPage "MSDS Add File Dialog")
    begin
        SuggestedLanguageCode := AddFileDialog.LanguageCodeField.Value();
        SuggestedVersionNo := AddFileDialog.VersionNoField.Value();
        AddFileDialog.Cancel().Invoke();
    end;

    [ModalPageHandler]
    procedure SendDialogHandler(var SendDialog: TestPage "MSDS Send Dialog")
    begin
        SuggestedLanguageCode := SendDialog.LanguageCodeField.Value();
        SendDialog.Cancel().Invoke();
    end;
}
