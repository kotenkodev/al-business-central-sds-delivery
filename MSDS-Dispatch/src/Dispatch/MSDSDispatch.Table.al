namespace MsdsDispatch.Dispatch;

using Microsoft.Foundation.Address;
using Microsoft.Inventory.Item;
using Microsoft.Sales.Customer;
using Microsoft.Sales.History;

table 50502 "MSDS Dispatch"
{
    // Posting an invoice creates the dispatch, so a user without an MSDS permission set needs these through our code only.
    InherentPermissions = rimX;
    InherentEntitlements = rimX;
    Caption = 'MSDS Dispatch';

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            DataClassification = SystemMetadata;
            AutoIncrement = true;
        }
        field(2; "Created At"; DateTime)
        {
            Caption = 'Created At';
            DataClassification = SystemMetadata;
        }
        field(3; "Reason"; Enum "MSDS Dispatch Reason")
        {
            Caption = 'Reason';
            DataClassification = SystemMetadata;
        }
        field(4; "Sales Invoice No."; Code[20])
        {
            Caption = 'Sales Invoice No.';
            TableRelation = "Sales Invoice Header"."No.";
            DataClassification = SystemMetadata;
        }
        field(5; "Customer No."; Code[20])
        {
            Caption = 'Customer No.';
            TableRelation = Customer."No.";
            DataClassification = SystemMetadata;
        }
        field(20; "Customer Name"; Text[100])
        {
            Caption = 'Customer Name';
            FieldClass = FlowField;
            CalcFormula = lookup(Customer.Name where("No." = field("Customer No.")));
            Editable = false;
        }
        field(6; "Recipient Email"; Text[80])
        {
            Caption = 'Recipient Email';
            DataClassification = EndUserIdentifiableInformation;
        }
        field(7; "Language Code"; Code[10])
        {
            Caption = 'Language Code';
            DataClassification = SystemMetadata;
        }
        field(8; "Status"; Enum "MSDS Dispatch Status")
        {
            Caption = 'Status';
            InitValue = Queued;
            DataClassification = SystemMetadata;
        }
        field(9; "Error Text"; Text[250])
        {
            Caption = 'Error Text';
            DataClassification = SystemMetadata;
        }
        field(10; "Retry Count"; Integer)
        {
            Caption = 'Retry Count';
            DataClassification = SystemMetadata;
        }
        field(11; "Sent At"; DateTime)
        {
            Caption = 'Sent At';
            DataClassification = SystemMetadata;
        }
        field(12; "Trigger Document Entry No."; Integer)
        {
            Caption = 'Trigger Document Entry No.';
            DataClassification = SystemMetadata;
        }
        field(13; "Line Count"; Integer)
        {
            Caption = 'Line Count';
            FieldClass = FlowField;
            Editable = false;
            CalcFormula = count("MSDS Dispatch Line" where("Dispatch Entry No." = field("Entry No.")));
        }
        field(14; "Next Retry At"; DateTime)
        {
            Caption = 'Next Retry At';
            DataClassification = SystemMetadata;
            Editable = false;
        }
        field(15; "Country/Region Code"; Code[10])
        {
            Caption = 'Country/Region Code';
            TableRelation = "Country/Region";
            DataClassification = CustomerContent;
        }
        field(16; "Order No."; Code[20])
        {
            Caption = 'Order No.';
            DataClassification = CustomerContent;
        }
        field(17; "External Document No."; Code[35])
        {
            Caption = 'External Document No.';
            DataClassification = CustomerContent;
        }
        field(21; "Processing Since"; DateTime)
        {
            Caption = 'Processing Since';
            DataClassification = SystemMetadata;
            Editable = false;
        }
        field(18; "Item Filter"; Code[20])
        {
            Caption = 'Item Filter';
            FieldClass = FlowFilter;
            TableRelation = Item."No.";
        }
        field(19; "Has Item"; Boolean)
        {
            Caption = 'Has Item';
            FieldClass = FlowField;
            Editable = false;
            CalcFormula = exist("MSDS Dispatch Line" where("Dispatch Entry No." = field("Entry No."), "Item No." = field("Item Filter")));
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(StatusCreatedAt; Status, "Created At")
        {
        }
        key(InvoiceCustReason; "Sales Invoice No.", "Customer No.", Reason)
        {
        }
        key(TriggerDocReasonStatus; "Trigger Document Entry No.", Reason, Status)
        {
        }
        key(StatusNextRetry; Status, "Next Retry At")
        {
        }
        key(CustomerStatus; "Customer No.", Status)
        {
        }
    }

    trigger OnInsert()
    begin
        if "Created At" = 0DT then
            "Created At" := CurrentDateTime();
    end;

    trigger OnDelete()
    var
        MSDSDispatchLine: Record "MSDS Dispatch Line";
    begin
        MSDSDispatchLine.SetRange("Dispatch Entry No.", "Entry No.");
        if not MSDSDispatchLine.IsEmpty() then
            MSDSDispatchLine.DeleteAll(true);
    end;

    /// <summary>
    /// Stops a user who may only read the dispatches. MSDS Dispatch Mgt may write them for every user because of posting,
    /// but this table has no Permissions property, so here the write needs the direct permission of the user.
    /// WritePermission is not used: it also asks for Delete, which MSDS USER does not have.
    /// </summary>
    procedure CheckUserCanChange()
    var
        Dispatch: Record "MSDS Dispatch";
    begin
        Dispatch.SetRange("Entry No.", 0);
        Dispatch.ModifyAll("Retry Count", 0);
    end;
}
