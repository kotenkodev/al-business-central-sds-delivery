namespace SdsDelivery.Setup;

using SdsDelivery.Senders;
using SdsDelivery.Storage;
using System.Globalization;

table 50500 "SDS Setup"
{
    Caption = 'SDS Setup';
    DataClassification = CustomerContent;

    fields
    {

        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
        }

        field(2; "Enabled"; Boolean)
        {
            Caption = 'Enabled';
            InitValue = true;
        }
        field(3; "Default Language Code"; Code[10])
        {
            Caption = 'Default Language Code';
            TableRelation = "Language";
        }
        field(4; "Warning Days"; Integer)
        {
            Caption = 'Warning Days';
            InitValue = 30;
        }
        field(5; "Max File Size (MB)"; Integer)
        {
            Caption = 'Max File Size (MB)';
            InitValue = 10;
            MinValue = 1;
        }
        field(6; "Max Retries"; Integer)
        {
            Caption = 'Max Retries';
            InitValue = 3;

        }
        field(7; "Sender Type"; Enum "SDS Sender Type")
        {
            Caption = 'Sender Type';
            InitValue = Stub;

        }
        field(8; "Block Posting Without SDS"; Boolean)
        {
            Caption = 'Block Posting Without SDS';
        }
        field(9; "Storage Type"; enum "SDS Storage Type")
        {
            Caption = 'Storage Type';
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }

    procedure GetSetup()
    begin
        if not Get() then begin
            Init();
            Insert();
        end;
    end;


}
