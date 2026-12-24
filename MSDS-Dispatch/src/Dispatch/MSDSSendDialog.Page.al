namespace MsdsDispatch.Dispatch;

using Microsoft.Sales.Customer;
using System.Email;
using System.Globalization;

page 50549 "MSDS Send Dialog"
{
    Caption = 'Send MSDS';
    PageType = StandardDialog;
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            group(Recipient)
            {
                Caption = 'Recipient';
                InstructionalText = 'The documents are sent at once and then count as received by the customer.';

                field(CustomerNoField; CustomerNo)
                {
                    Caption = 'Customer No.';
                    ToolTip = 'Specifies the customer who gets the documents.';
                    TableRelation = Customer."No.";
                    Editable = not IsCustomerFixed;
                    ShowMandatory = true;

                    trigger OnValidate()
                    begin
                        SetCustomerDefaults();
                    end;
                }
                field(CustomerNameField; CustomerName)
                {
                    Caption = 'Customer Name';
                    ToolTip = 'Specifies the customer name.';
                    Editable = false;
                }
                field(RecipientEmailField; RecipientEmail)
                {
                    Caption = 'Recipient Email';
                    ToolTip = 'Specifies the email address that the documents are sent to. It comes from the customer card. A change here is only for this email.';
                    ExtendedDatatype = EMail;
                    ShowMandatory = true;
                }
                field(LanguageCodeField; LanguageCode)
                {
                    Caption = 'Language Code';
                    ToolTip = 'Specifies the language of the documents and of the email. It comes from the country of the customer.';
                    TableRelation = Language.Code;
                    Editable = not IsLanguageFixed;
                    ShowMandatory = true;
                }
            }
        }
    }

    var
        CustomerNo: Code[20];
        CustomerName: Text[100];
        RecipientEmail: Text[80];
        LanguageCode: Code[10];
        IsCustomerFixed: Boolean;
        IsLanguageFixed: Boolean;
        IncompleteErr: Label 'Enter the customer, the email and the language.', Comment = 'Error when a field of the Send MSDS dialog is empty';

    trigger OnQueryClosePage(CloseAction: Action): Boolean
    var
        EmailAccount: Codeunit "Email Account";
    begin
        if CloseAction <> Action::OK then
            exit(true);
        if (CustomerNo = '') or (RecipientEmail = '') or (LanguageCode = '') then
            Error(IncompleteErr);
        EmailAccount.ValidateEmailAddresses(RecipientEmail);
        exit(true);
    end;

    /// <summary>
    /// Fixes the customer. Call before the page is run.
    /// </summary>
    procedure SetCustomer(NewCustomerNo: Code[20])
    begin
        CustomerNo := NewCustomerNo;
        IsCustomerFixed := true;
        SetCustomerDefaults();
    end;

    /// <summary>
    /// Fixes the language to that of the documents. Call before the page is run.
    /// </summary>
    procedure SetLanguage(NewLanguageCode: Code[10])
    begin
        LanguageCode := NewLanguageCode;
        IsLanguageFixed := true;
    end;

    procedure GetCustomerNo(): Code[20]
    begin
        exit(CustomerNo);
    end;

    procedure GetRecipientEmail(): Text[80]
    begin
        exit(RecipientEmail);
    end;

    procedure GetLanguageCode(): Code[10]
    begin
        exit(LanguageCode);
    end;

    local procedure SetCustomerDefaults()
    var
        Customer: Record Customer;
        MSDSDispatchMgt: Codeunit "MSDS Dispatch Mgt";
    begin
        Customer.SetLoadFields(Name, "E-Mail");
        if not Customer.Get(CustomerNo) then
            Clear(Customer);
        CustomerName := Customer.Name;
        RecipientEmail := Customer."E-Mail";
        if not IsLanguageFixed then
            LanguageCode := MSDSDispatchMgt.GetCustomerLanguage(CustomerNo);
    end;
}
