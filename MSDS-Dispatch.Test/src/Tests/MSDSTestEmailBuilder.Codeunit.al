namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;
using MsdsDispatch.Dispatch;
using MsdsDispatch.Documents;
using MsdsDispatch.Senders;
using System.Globalization;
using System.TestLibraries.Utilities;

codeunit 50567 "MSDS Test Email Builder"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure DeliverySubjectContainsOrderNo()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        Subject: Text;
        Body: Text;
    begin
        CreateDeliveryDispatch(MSDSDispatch, Item, 'SO-1001', '');

        BuildEmail(MSDSDispatch, Subject, Body);

        Assert.AreEqual('Safety Data Sheets for order SO-1001', Subject, 'The subject must name the sales order.');
    end;

    [Test]
    procedure DeliverySubjectFallsBackToInvoiceNo()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        Subject: Text;
        Body: Text;
    begin
        CreateDeliveryDispatch(MSDSDispatch, Item, '', '');

        BuildEmail(MSDSDispatch, Subject, Body);

        Assert.AreEqual('Safety Data Sheets for invoice ' + MSDSDispatch."Sales Invoice No.", Subject, 'Without an order the subject must name the invoice.');
    end;

    [Test]
    procedure DeliveryBodyListsItemsVersionsAndReferences()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        Subject: Text;
        Body: Text;
    begin
        CreateDeliveryDispatch(MSDSDispatch, Item, 'SO-1001', 'PO-CUST-77');

        BuildEmail(MSDSDispatch, Subject, Body);

        Assert.IsTrue(Body.Contains('SO-1001'), 'The body must name the sales order.');
        Assert.IsTrue(Body.Contains('PO-CUST-77'), 'The body must name the order reference of the customer.');
        Assert.IsTrue(Body.Contains(MSDSDispatch."Sales Invoice No."), 'The body must name the invoice.');
        Assert.IsTrue(Body.Contains('<td>' + Item."No." + '</td>'), 'The body must list the item no.');
        Assert.IsTrue(Body.Contains('<td>' + Item.Description + '</td>'), 'The body must list the item description.');
        Assert.IsTrue(Body.Contains('<td>V1</td>'), 'The body must list the MSDS version.');
        Assert.IsTrue(Body.Contains('<td>2026-01-15</td>'), 'The body must list the revision date as yyyy-mm-dd.');
    end;

    [Test]
    procedure BodyUsesItemTranslationOfDispatchLanguage()
    var
        Item: Record Item;
        ItemTranslation: Record "Item Translation";
        MSDSDispatch: Record "MSDS Dispatch";
        Subject: Text;
        Body: Text;
    begin
        CreateDeliveryDispatch(MSDSDispatch, Item, 'SO-1001', '');
        ItemTranslation.Init();
        ItemTranslation."Item No." := Item."No.";
        ItemTranslation."Language Code" := MSDSDispatch."Language Code";
        ItemTranslation.Description := 'Translated description';
        ItemTranslation.Insert();

        BuildEmail(MSDSDispatch, Subject, Body);

        Assert.IsTrue(Body.Contains('<td>Translated description</td>'), 'The body must use the item translation of the dispatch language.');
    end;

    [Test]
    procedure BodyEscapesHtml()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        Subject: Text;
        Body: Text;
    begin
        CreateDeliveryDispatch(MSDSDispatch, Item, 'SO-1001', 'A&B <1>');
        Item.Description := 'Acid <b> & "Co"';
        Item.Modify();

        BuildEmail(MSDSDispatch, Subject, Body);

        Assert.IsTrue(Body.Contains('A&amp;B &lt;1&gt;'), 'The order reference must be HTML-encoded.');
        Assert.IsTrue(Body.Contains('Acid &lt;b&gt; &amp; &quot;Co&quot;'), 'The item description must be HTML-encoded.');
        Assert.IsFalse(Body.Contains('<b> &'), 'Raw HTML from the data must not reach the body.');
    end;

    [Test]
    procedure UpdateSubjectAndBodyNameItemAndReplacedVersion()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        Subject: Text;
        Body: Text;
    begin
        CreateUpdateDispatch(MSDSDispatch, Item);

        BuildEmail(MSDSDispatch, Subject, Body);

        Assert.AreEqual('Updated Safety Data Sheet: ' + Item."No." + ' ' + Item.Description, Subject, 'The update subject must name the item.');
        Assert.IsTrue(Body.Contains('Version V2 replaces version V1.'), 'The update body must name the replaced version.');
        Assert.IsTrue(Body.Contains('Article 31(9)'), 'The update body must give the reason for the update.');
        Assert.IsTrue(Body.Contains('<td>V2</td>'), 'The update body must list the new version.');
    end;

    [Test]
    procedure UpdateLineStoresReplacedVersion()
    var
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
    begin
        CreateUpdateDispatch(MSDSDispatch, Item);

        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual('V2', MSDSDispatchLine."Version No.", 'The update line must hold the new version.');
        Assert.AreEqual('V1', MSDSDispatchLine."Replaced Version No.", 'The update line must hold the version it replaces.');
    end;

    [Test]
    procedure FirstVersionInLanguageHasNoReplacedVersion()
    var
        Customer: Record Customer;
        Item: Record Item;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        SDSVersion1: Record "MSDS SDS Version";
        SDSVersion2: Record "MSDS SDS Version";
        Subject: Text;
        Body: Text;
        NewLangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        NewLangCode := MSDSTestLibrary.GetTestLanguageCode('MSDSEB2');
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(NewLangCode));
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), 'V1', SDSVersion1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", NewLangCode, 'V1', SDSVersion2);

        FindUpdateDispatch(Customer."No.", MSDSDispatch);
        MSDSDispatchLine.SetRange("Dispatch Entry No.", MSDSDispatch."Entry No.");
        MSDSDispatchLine.FindFirst();
        Assert.AreEqual('', MSDSDispatchLine."Replaced Version No.", 'The first version in a language replaces nothing.');
        BuildEmail(MSDSDispatch, Subject, Body);
        Assert.IsFalse(Body.Contains('replaces version'), 'Without a replaced version the body must not name one.');
    end;

    [Test]
    procedure AttachmentNameFromSDSLanguageVersion()
    var
        MSDSDispatchLine: Record "MSDS Dispatch Line";
        MSDSEmailBuilder: Codeunit "MSDS Email Builder";
    begin
        MSDSDispatchLine."Item No." := 'ITEM-1';
        MSDSDispatchLine."SDS No." := 'ACID-10';
        MSDSDispatchLine."Version No." := 'V2/2026';

        Assert.AreEqual('ACID-10_LTH_V2-2026.pdf', MSDSEmailBuilder.GetAttachmentName(MSDSDispatchLine, 'LTH'), 'The attachment name must be SDS_language_version.pdf without invalid characters.');
    end;

    [Test]
    procedure BuildUsesDispatchLanguageAndRestoresGlobalLanguage()
    var
        Language: Record Language;
        MSDSDispatch: Record "MSDS Dispatch";
        MSDSEmailBuilder: Codeunit "MSDS Email Builder";
        OriginalLanguageId: Integer;
        Subject: Text;
        Body: Text;
    begin
        if not Language.Get('MSDSLT') then begin
            Language.Code := 'MSDSLT';
            Language.Name := 'MSDS Test Lithuanian';
            Language."Windows Language ID" := 1063;
            Language.Insert();
        end;
        MSDSDispatch."Language Code" := Language.Code;
        MSDSDispatch."Order No." := 'SO-1001';
        OriginalLanguageId := GlobalLanguage();

        MSDSEmailBuilder.Build(MSDSDispatch, Subject, Body);

        Assert.AreEqual('Saugos duomenų lapai užsakymui SO-1001', Subject, 'The subject must be in the language of the dispatch.');
        Assert.AreEqual(OriginalLanguageId, GlobalLanguage(), 'Build must restore the language of the session.');
    end;

    local procedure CreateDeliveryDispatch(var MSDSDispatch: Record "MSDS Dispatch"; var Item: Record Item; OrderNo: Code[20]; ExternalDocumentNo: Code[35])
    var
        SDSVersion: Record "MSDS SDS Version";
        SalesInvoiceHeader: Record "Sales Invoice Header";
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
        InvNo: Code[20];
    begin
        InvNo := MSDSTestLibrary.PrepareDispatchScenario(true, 'customer@example.com', true, true, 1, Item, SDSVersion);
        Item.Description := 'Test chemical';
        Item.Modify();
        SDSVersion."Revision Date" := 20260115D;
        SDSVersion.Modify();
        SalesInvoiceHeader.Get(InvNo);
        SalesInvoiceHeader."Order No." := OrderNo;
        SalesInvoiceHeader."External Document No." := ExternalDocumentNo;
        SalesInvoiceHeader.Modify();

        MSDSDispatchMgt.CreateInvoiceDispatch(InvNo);

        MSDSDispatch.SetRange("Sales Invoice No.", InvNo);
        MSDSDispatch.FindFirst();
    end;

    local procedure CreateUpdateDispatch(var MSDSDispatch: Record "MSDS Dispatch"; var Item: Record Item)
    var
        Customer: Record Customer;
        SDSVersion1: Record "MSDS SDS Version";
        SDSVersion2: Record "MSDS SDS Version";
        LangCode: Code[10];
    begin
        MSDSTestLibrary.EnsureMSDSEnabled();
        LangCode := MSDSTestLibrary.GetTestLanguageCode();
        MSDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', MSDSTestLibrary.GetTestCountryCode(LangCode));
        MSDSTestLibrary.CreateMSDSItem(Item, true);
        Item.Description := 'Test chemical';
        Item.Modify();
        MSDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);
        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V1', SDSVersion1);

        MSDSTestLibrary.CreateActiveDocument(Item."No.", LangCode, 'V2', SDSVersion2);

        FindUpdateDispatch(Customer."No.", MSDSDispatch);
    end;

    local procedure FindUpdateDispatch(CustomerNo: Code[20]; var MSDSDispatch: Record "MSDS Dispatch")
    begin
        MSDSDispatch.SetRange("Customer No.", CustomerNo);
        MSDSDispatch.SetRange(Reason, MSDSDispatch.Reason::Update);
        MSDSDispatch.FindFirst();
    end;

    local procedure BuildEmail(MSDSDispatch: Record "MSDS Dispatch"; var Subject: Text; var Body: Text)
    var
        MSDSEmailBuilder: Codeunit "MSDS Email Builder";
    begin
        MSDSEmailBuilder.Build(MSDSDispatch, Subject, Body);
    end;
}
