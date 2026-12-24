namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.History;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50566 "MSDS Test Dispatch Links"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure ItemDispatchFilterFindsOnlyDispatchesWithItem()
    var
        Item: Record Item;
        OtherItem: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := CreateDispatchForNewItem(Item);
        CreateDispatchForNewItem(OtherItem);

        MSDSDispatchMgt.SetItemDispatchFilter(MSDSDispatch, Item."No.");

        Assert.RecordCount(MSDSDispatch, 1);
        MSDSDispatch.FindFirst();
        Assert.AreEqual(InvNo, MSDSDispatch."Sales Invoice No.", 'Only the dispatch with a line for the item must be found.');
    end;

    [Test]
    procedure ItemCardOpensDispatchesOfItem()
    var
        Item: Record Item;
        OtherItem: Record Item;
        ItemCard: TestPage "Item Card";
        DispatchList: TestPage "MSDS Dispatch List";
        InvNo: Code[20];
    begin
        InvNo := CreateDispatchForNewItem(Item);
        CreateDispatchForNewItem(OtherItem);

        ItemCard.OpenView();
        ItemCard.GoToRecord(Item);
        DispatchList.Trap();
        ItemCard."MSDS Dispatches".Invoke();

        Assert.IsTrue(DispatchList.First(), 'The list must show the dispatch of the item.');
        Assert.AreEqual(InvNo, DispatchList."Sales Invoice No.".Value(), 'The list must show the dispatch of the item.');
        Assert.IsFalse(DispatchList.Next(), 'The list must not show dispatches of other items.');
    end;

    [Test]
    procedure DispatchListShowsNewestFirst()
    var
        Item: Record Item;
        DispatchList: TestPage "MSDS Dispatch List";
        OlderInvNo: Code[20];
        NewestInvNo: Code[20];
    begin
        OlderInvNo := CreateDispatchForNewItem(Item);
        NewestInvNo := CreateDispatchForNewItem(Item);

        DispatchList.OpenView();

        DispatchList.First();
        Assert.AreEqual(NewestInvNo, DispatchList."Sales Invoice No.".Value(), 'The newest dispatch must be on top.');
        DispatchList.Next();
        Assert.AreEqual(OlderInvNo, DispatchList."Sales Invoice No.".Value(), 'The older dispatch must follow.');
    end;

    [Test]
    procedure PostedInvoiceOpensItsDispatches()
    var
        Item: Record Item;
        OtherItem: Record Item;
        SalesInvoiceHeader: Record "Sales Invoice Header";
        PostedSalesInvoice: TestPage "Posted Sales Invoice";
        DispatchList: TestPage "MSDS Dispatch List";
        InvNo: Code[20];
    begin
        InvNo := CreateDispatchForNewItem(Item);
        CreateDispatchForNewItem(OtherItem);
        SalesInvoiceHeader.Get(InvNo);

        PostedSalesInvoice.OpenView();
        PostedSalesInvoice.GoToRecord(SalesInvoiceHeader);
        DispatchList.Trap();
        PostedSalesInvoice."MSDS Dispatches".Invoke();

        Assert.IsTrue(DispatchList.First(), 'The list must show the dispatch of the invoice.');
        Assert.AreEqual(InvNo, DispatchList."Sales Invoice No.".Value(), 'The list must show the dispatch of the invoice.');
        Assert.IsFalse(DispatchList.Next(), 'The list must not show dispatches of other invoices.');
    end;

    local procedure CreateDispatchForNewItem(var Item: Record Item) InvNo: Code[20]
    var
        MSDSDocument: Record "MSDS Document";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, MSDSDocument);
        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);
    end;
}
