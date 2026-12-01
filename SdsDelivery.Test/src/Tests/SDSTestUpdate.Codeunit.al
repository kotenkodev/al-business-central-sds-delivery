codeunit 50555 "SDS Test Update"
{
    Subtype = Test;

    var
        Assert: Codeunit "Library Assert";
        SDSTestLibrary: Codeunit "SDS Test Library";

    [Test]
    procedure ActivateNewVersionCreatesUpdateDeliveries()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDeliveryLine: Record "SDS Delivery Line";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 10, 1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument1);
        SDSDocumentMgt.Activate(SDSDocument1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument2);
        SDSDocument2.Validate("Version No.", 'V2');
        SDSDocument2.Modify();
        SDSDocumentMgt.Activate(SDSDocument2);

        SDSDelivery.SetRange("Customer No.", Customer."No.");
        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        SDSDelivery.SetRange("Trigger Document Entry No.", SDSDocument2."Entry No.");
        Assert.RecordCount(SDSDelivery, 1);
        SDSDelivery.FindFirst();
        Assert.AreEqual(SDSDelivery.Status::Pending, SDSDelivery.Status, 'Update delivery should start as Pending.');

        SDSDeliveryLine.SetRange("Delivery Entry No.", SDSDelivery."Entry No.");
        Assert.RecordCount(SDSDeliveryLine, 1);
        SDSDeliveryLine.FindFirst();
        Assert.AreEqual(SDSDocument2."Entry No.", SDSDeliveryLine."SDS Document Entry No.", 'Line should point to new SDS version.');
    end;

    [Test]
    procedure FirstActivationCreatesNoUpdateDeliveries()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, true, 'customer@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument);
        SDSDocumentMgt.Activate(SDSDocument);

        SDSDelivery.SetRange("Customer No.", Customer."No.");
        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        Assert.RecordIsEmpty(SDSDelivery);
    end;

    [Test]
    procedure OnlyCustomersFromLast12MonthsGetUpdate()
    var
        OldCustomer: Record Customer;
        RecentCustomer: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(OldCustomer, true, 'old@example.com', LangCode);
        SDSTestLibrary.CreateCustomer(RecentCustomer, true, 'recent@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);

        SDSTestLibrary.CreatePostedInvoiceWithDate(OldCustomer."No.", Item."No.", CalcDate('<-13M>', Today()), 1);
        SDSTestLibrary.CreatePostedInvoiceWithDate(RecentCustomer."No.", Item."No.", CalcDate('<-2M>', Today()), 1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument1);
        SDSDocumentMgt.Activate(SDSDocument1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument2);
        SDSDocument2.Validate("Version No.", 'V2');
        SDSDocument2.Modify();
        SDSDocumentMgt.Activate(SDSDocument2);

        SDSDelivery.SetRange("Customer No.", OldCustomer."No.");
        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        Assert.RecordIsEmpty(SDSDelivery);

        SDSDelivery.SetRange("Customer No.", RecentCustomer."No.");
        Assert.RecordCount(SDSDelivery, 1);
    end;

    [Test]
    procedure CustomerWithDeliveryDisabledGetsNoUpdate()
    var
        Customer: Record Customer;
        Item: Record Item;
        SDSDelivery: Record "SDS Delivery";
        SDSDocument1: Record "SDS Document";
        SDSDocument2: Record "SDS Document";
        SDSDocumentMgt: Codeunit "SDS Document Mgt";
        LangCode: Code[10];
    begin
        SDSTestLibrary.EnsureSDSEnabled();
        LangCode := SDSTestLibrary.GetTestLanguageCode();
        SDSTestLibrary.CreateCustomer(Customer, false, 'disabled@example.com', LangCode);
        SDSTestLibrary.CreateSDSItem(Item, true);
        SDSTestLibrary.CreatePostedInvoiceWithDate(Customer."No.", Item."No.", Today() - 5, 1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument1);
        SDSDocumentMgt.Activate(SDSDocument1);

        SDSTestLibrary.CreateDocument(Item."No.", LangCode, SDSDocument2);
        SDSDocument2.Validate("Version No.", 'V2');
        SDSDocument2.Modify();
        SDSDocumentMgt.Activate(SDSDocument2);

        SDSDelivery.SetRange("Customer No.", Customer."No.");
        SDSDelivery.SetRange(Reason, SDSDelivery.Reason::Update);
        Assert.RecordIsEmpty(SDSDelivery);
    end;
}
