namespace SdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using SdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50554 "SDS Test Expiry"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure ExpiryCheckMarksOverdueDocuments()
    var
        Item: Record Item;
        DocA: Record "SDS Document";
    begin
        SDSTestLibrary.CreateItem(Item);
        SDSTestLibrary.CreateDocument(Item."No.", SDSTestLibrary.GetTestLanguageCode(), DocA);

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
        LangA := SDSTestLibrary.GetTestLanguageCode();

        SDSTestLibrary.CreateItem(Item1);
        SDSTestLibrary.CreateDocument(Item1."No.", LangA, Doc1);

        SDSTestLibrary.CreateItem(Item2);
        SDSTestLibrary.CreateDocument(Item2."No.", LangA, Doc2);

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
