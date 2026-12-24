namespace MsdsDispatch.Test.Tests;

using Microsoft.Inventory.Item;
using MsdsDispatch.Documents;
using System.TestLibraries.Utilities;

codeunit 50554 "MSDS Test Expiry"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        MSDSTestLibrary: Codeunit "MSDS Test Library";

    [Test]
    procedure ExpiryCheckMarksOverdueDocuments()
    var
        Item: Record Item;
        DocA: Record "MSDS SDS Version";
    begin
        MSDSTestLibrary.CreateItem(Item);
        MSDSTestLibrary.CreateDocument(Item."No.", MSDSTestLibrary.GetTestLanguageCode(), DocA);

        DocA."Valid Until" := Today() - 1;
        DocA.Status := DocA.Status::Active;
        DocA.Modify();

        Codeunit.Run(Codeunit::"MSDS Expiry Check");

        DocA.Get(DocA."Entry No.");

        Assert.AreEqual(DocA.Status::Expired, DocA.Status, 'MSDS Expiry Check did not mark the document as expired.');
    end;

    [Test]
    procedure ExpiryCheckKeepsValidDocuments()
    var
        Item1: Record Item;
        Item2: Record Item;
        Doc1: Record "MSDS SDS Version";
        Doc2: Record "MSDS SDS Version";
        LangA: Code[10];
    begin
        LangA := MSDSTestLibrary.GetTestLanguageCode();

        MSDSTestLibrary.CreateItem(Item1);
        MSDSTestLibrary.CreateDocument(Item1."No.", LangA, Doc1);

        MSDSTestLibrary.CreateItem(Item2);
        MSDSTestLibrary.CreateDocument(Item2."No.", LangA, Doc2);

        Doc1."Valid Until" := Today() + 1;
        Doc1.Status := Doc1.Status::Active;
        Doc1.Modify();

        Doc2.Status := Doc2.Status::Active;
        Doc2.Modify();

        Codeunit.Run(Codeunit::"MSDS Expiry Check");

        Doc1.Get(Doc1."Entry No.");
        Doc2.Get(Doc2."Entry No.");

        Assert.AreEqual(Doc1.Status::Active, Doc1.Status, 'Document with future Valid Until must stay Active.');
        Assert.AreEqual(Doc2.Status::Active, Doc2.Status, 'Document without Valid Until must stay Active.');
    end;
}
