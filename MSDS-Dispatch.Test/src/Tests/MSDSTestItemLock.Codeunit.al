namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50565 "MSDS Test Item Lock"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure NewDocumentFromItemCardHasLockedItem()
    var
        Item: Record Item;
        ItemCard: TestPage "Item Card";
        DocumentList: TestPage "MSDS Document List";
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        OpenDocumentListFromItemCard(Item, ItemCard, DocumentList);

        DocumentList.New();

        Assert.AreEqual(Item."No.", DocumentList."Item No.".Value(), 'A new document from the item card must belong to that item.');
        Assert.IsFalse(DocumentList."Item No.".Editable(), 'Item No. must not be editable when the list is opened from the item card.');
    end;

    [Test]
    procedure DocumentCardFromItemCardHasLockedItem()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        ItemCard: TestPage "Item Card";
        DocumentList: TestPage "MSDS Document List";
        DocumentCard: TestPage "MSDS Document Card";
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);
        OpenDocumentListFromItemCard(Item, ItemCard, DocumentList);

        DocumentCard.Trap();
        DocumentList.First();
        DocumentList.Edit().Invoke();

        Assert.AreEqual(Item."No.", DocumentCard."Item No.".Value(), 'The card must show the document of the item.');
        Assert.IsFalse(DocumentCard."Item No.".Editable(), 'Item No. must not be editable on a draft opened from the item card.');
    end;

    [Test]
    procedure DocumentCardOpenedDirectlyHasEditableItem()
    var
        Item: Record Item;
        MSDSDocument: Record "MSDS Document";
        DocumentCard: TestPage "MSDS Document Card";
    begin
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), MSDSDocument);

        DocumentCard.OpenEdit();
        DocumentCard.GoToRecord(MSDSDocument);

        Assert.IsTrue(DocumentCard."Item No.".Editable(), 'Item No. must stay editable on a draft opened outside the item card.');
    end;

    [Test]
    procedure DocumentListOpenedDirectlyHasEditableItem()
    var
        DocumentList: TestPage "MSDS Document List";
    begin
        DocumentList.OpenEdit();

        Assert.IsTrue(DocumentList."Item No.".Editable(), 'Item No. must stay editable when the list is opened outside the item card.');
    end;

    local procedure OpenDocumentListFromItemCard(Item: Record Item; var ItemCard: TestPage "Item Card"; var DocumentList: TestPage "MSDS Document List")
    begin
        ItemCard.OpenView();
        ItemCard.GoToRecord(Item);
        DocumentList.Trap();
        ItemCard."MSDS Documents".Invoke();
    end;
}
