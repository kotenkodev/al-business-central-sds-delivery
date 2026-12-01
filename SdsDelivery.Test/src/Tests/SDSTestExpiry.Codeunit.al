namespace SdsDelivery.Test.Tests;

using Microsoft.Inventory.Item;
using SdsDelivery.Documents;
using System.TestLibraries.Utilities;

codeunit 50554 "SDS Test Expiry"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure ExpiryCheckMarksOverdueDocuments()
    var
        Item: Record Item;
        DocA: Record "SDS Document";
    begin
        SDSLibrary.CreateItem(Item);
        SDSLibrary.CreateDocument(Item."No.", SDSLibrary.GetTestLanguageCode('SDST'), DocA);

        DocA."Valid Until" := Today() - 1;
        DocA.Status := DocA.Status::Active;
        DocA.Modify();

        Codeunit.Run(Codeunit::"SDS Expiry Check");

        DocA.Get(DocA."Entry No.");

        Assert.AreEqual(DocA.Status::Expired, DocA.Status, 'SDS Expiry Check did not mark the document as expired.');
    end;

    [Test]
    procedure ExpiryCheckKeepsValidDocuments()
    var
        Item1: Record Item;
        Item2: Record Item;
        Doc1: Record "SDS Document";
        Doc2: Record "SDS Document";
        LangA: Code[10];
    begin
        LangA := SDSLibrary.GetTestLanguageCode('SDST');

        SDSLibrary.CreateItem(Item1);
        SDSLibrary.CreateDocument(Item1."No.", LangA, Doc1);

        SDSLibrary.CreateItem(Item2);
        SDSLibrary.CreateDocument(Item2."No.", LangA, Doc2);

        Doc1."Valid Until" := Today() + 1;
        Doc1.Status := Doc1.Status::Active;
        Doc1.Modify();

        Doc2.Status := Doc2.Status::Active;
        Doc2.Modify();

        Codeunit.Run(Codeunit::"SDS Expiry Check");

        Doc1.Get(Doc1."Entry No.");
        Doc2.Get(Doc2."Entry No.");

        Assert.AreEqual(Doc1.Status::Active, Doc1.Status, 'Document with future Valid Until must stay Active.');
        Assert.AreEqual(Doc2.Status::Active, Doc2.Status, 'Document without Valid Until must stay Active.');
    end;

}
