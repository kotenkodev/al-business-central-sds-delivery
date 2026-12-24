namespace MsdsDispatch.Setup;

using MsdsDispatch.Senders;
using MsdsDispatch.Storage;

table 50500 "MSDS Setup"
{
    // Posting an invoice creates the dispatch, so a user without an MSDS permission set needs these through our code only.
    InherentPermissions = rimX;
    InherentEntitlements = rimX;
    Permissions = tabledata "MSDS Setup" = ri;
    Caption = 'MSDS Setup';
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
        field(7; "Sender Type"; Enum "MSDS Sender Type")
        {
            Caption = 'Sender Type';
            InitValue = Email;
        }
        field(9; "Storage Type"; Enum "MSDS Storage Type")
        {
            Caption = 'Storage Type';
        }
        field(10; "Azure Blob Endpoint"; Text[250])
        {
            Caption = 'Azure Blob Endpoint';
            InitValue = 'http://host.docker.internal:10000/%1';
        }
        field(11; "Azure Blob Container"; Text[100])
        {
            Caption = 'Azure Blob Container';
            InitValue = 'msds-dispatch';
        }
        field(12; "Azure Storage Account"; Text[100])
        {
            Caption = 'Azure Storage Account';
            InitValue = 'devstoreaccount1';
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

    procedure SetAzureStorageKey(SecretKey: SecretText)
    begin
        if SecretKey.IsEmpty() then begin
            if IsolatedStorage.Contains(AzureStorageKeyLbl, DataScope::Company) then
                IsolatedStorage.Delete(AzureStorageKeyLbl, DataScope::Company);
            exit;
        end;

        if EncryptionEnabled() then
            IsolatedStorage.SetEncrypted(AzureStorageKeyLbl, SecretKey, DataScope::Company)
        else
            IsolatedStorage.Set(AzureStorageKeyLbl, SecretKey, DataScope::Company);
    end;

    procedure GetAzureStorageKey(var SecretKey: SecretText): Boolean
    begin
        exit(IsolatedStorage.Get(AzureStorageKeyLbl, DataScope::Company, SecretKey));
    end;

    procedure HasAzureStorageKey(): Boolean
    begin
        exit(IsolatedStorage.Contains(AzureStorageKeyLbl, DataScope::Company));
    end;

    var
        AzureStorageKeyLbl: Label 'MsdsDispatch-AzureStorageKey', Locked = true;
}
