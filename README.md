# SDS Delivery

A Microsoft Dynamics 365 Business Central AL extension (Runtime `18.0` / BC `29.1`) that manages Safety Data Sheets (SDS) for chemical items, automatically queues and delivers them to customers on posted sales invoices, tracks delivery logs, and notifies recent customers when a new SDS version is activated.

---

## Configuration & Environment

- **Main App (`SdsDelivery`)**: ID `b9d0ac96-b939-485d-b7f8-cff87471cb2a`, ID Range `50500`–`50549`, no test-library dependencies.
- **Test & Demo App (`SdsDelivery.Test`)**: ID `0106d1ce-115e-4a27-93ea-035ed1ac4b84`, ID Range `50550`–`50599`, depends on `SDS Delivery`, `Library Assert`, and `Application Test Library`.
- **Publisher**: `Default Publisher`
- **Application Target**: `29.1.57326.58076`
- **Runtime**: `18.0`
- **Target**: `Cloud` (`NoImplicitWith`)
- **Target Server**: `http://test:7049/BC` (Docker Container, tenant: `default`, authentication: `UserPassword`)

---

## End-to-End Business Flow

1. **Manage SDS Documents**: Staff create SDS records per `Item No.` and `Language Code`, set `Revision Date` and `Valid Until`, attach a PDF file, and run **Activate** (which marks any previous `Active` version for the same item + language as `Superseded`).
2. **Post Sales Invoice**: When a Sales Invoice is posted (`OnAfterPostSalesDoc`), the subscriber collects unique items with `SDS Required = true` and creates a single `SDS Delivery` header (`Pending`) with one `SDS Delivery Line` per unique item (snapshotting `Version No.` and `File Name`).
   - If the customer has `SDS Delivery Enabled = false`, no delivery is created.
   - If the customer has no email or any required item lacks a valid `Active` SDS, the delivery is marked `Failed` with an error summary — **without rolling back or blocking the posted invoice**.
3. **Background Queue Processing**: A `Job Queue Entry` runs `SDS Delivery Processor` (`50523`), executing each `Pending` delivery in an isolated `Codeunit.Run` transaction via the `SDS Sender` interface (`Stub` or `Email`). Failures increment `Retry Count` up to `Max Retries` before marking `Failed`.
4. **Daily Expiry Check**: A daily `Job Queue Entry` runs `SDS Expiry Check` (`50527`), transitioning `Active` documents whose `Valid Until < Today()` (excluding blank `0D`) to `Expired`.
5. **Version Update Distribution**: Activating a new SDS version that supersedes a previously `Active` document finds customers who purchased the item in the last 12 months and queues `Update` deliveries.

---

## Key Architecture & Design Decisions

- **Async Delivery via Job Queue**: Posting subscribers never send emails directly and never call `Commit()`. Emails cannot be rolled back if posting fails, and email failures must never abort invoice posting.
- **Extensible Interfaces**:
  - `interface "SDS Sender"` (implemented by `enum "SDS Sender Type"`): decouples delivery processing from transport (`Stub`, `Email`, and test-double `Failing`).
  - `interface "SDS File Storage"` (implemented by `enum "SDS Storage Type"`): decouples document storage (`Blob` in BC database vs `External` stub for Azure/SharePoint). Documents store their own `Storage Type` so existing files remain readable if setup changes.
- **Delivery Snapshots**: `SDS Delivery Line` copies `Version No.` and `File Name` at creation time so historical delivery logs remain accurate even after newer SDS versions are uploaded.
- **Language Fallback**: `FindActiveDocument` first looks for an `Active`, non-expired SDS in the customer's `Language Code`, falling back to `SDS Setup."Default Language Code"` if configured.

---

## Project Structure

```text
al-extension-app-3/
├─ README.md
├─ sds-delivery.code-workspace
├─ SdsDelivery/
│  ├─ app.json
│  ├─ .vscode/
│  │  ├─ launch.json
│  │  └─ settings.json
│  └─ src/
│     ├─ Tables/
│     ├─ TableExt/
│     ├─ Enums/
│     ├─ Interfaces/
│     ├─ Codeunits/
│     │  ├─ Documents/
│     │  ├─ Delivery/
│     │  ├─ Senders/
│     │  └─ Lifecycle/
│     ├─ Pages/
│     ├─ PageExt/
│     └─ Permissions/
└─ SdsDelivery.Test/
   ├─ app.json
   ├─ .vscode/
   │  ├─ launch.json
   │  └─ settings.json
   └─ src/
      ├─ Codeunits/
      ├─ EnumExt/
      └─ Pages/
```

---

## Object Inventory (`50500`–`50599`)

### Main Objects (`src/`, `50500`–`50549`)

| ID | Type | Name | File |
| --- | --- | --- | ---
| `50500` | Table | `SDS Setup` | `Tables/SDSSetup.Table.al` |
| `50501` | Table | `SDS Document` | `Tables/SDSDocument.Table.al` |
| `50502` | Table | `SDS Delivery` | `Tables/SDSDelivery.Table.al` |
| `50503` | Table | `SDS Delivery Line` | `Tables/SDSDeliveryLine.Table.al` |
| `50504` | TableExtension | `SDS Customer Ext` | `TableExt/SDSCustomerExt.TableExt.al` |
| `50505` | TableExtension | `SDS Item Ext` | `TableExt/SDSItemExt.TableExt.al` |
| `50506` | Enum | `SDS Document Status` | `Enums/SDSDocumentStatus.Enum.al` |
| `50507` | Enum | `SDS Delivery Status` | `Enums/SDSDeliveryStatus.Enum.al` |
| `50508` | Enum | `SDS Delivery Reason` | `Enums/SDSDeliveryReason.Enum.al` |
| `50509` | Enum | `SDS Line Status` | `Enums/SDSLineStatus.Enum.al` |
| `50510` | Enum | `SDS Sender Type` | `Enums/SDSSenderType.Enum.al` |
| `50511` | Enum | `SDS Storage Type` | `Enums/SDSStorageType.Enum.al` |
| — | Interface | `SDS Sender` | `Interfaces/SDSSender.Interface.al` |
| — | Interface | `SDS File Storage` | `Interfaces/SDSFileStorage.Interface.al` |
| `50520` | Codeunit | `SDS Document Mgt` | `Codeunits/Documents/SDSDocumentMgt.Codeunit.al` |
| `50521` | Codeunit | `SDS Delivery Mgt` | `Codeunits/Delivery/SDSDeliveryMgt.Codeunit.al` |
| `50522` | Codeunit | `SDS Sales Subscribers` | `Codeunits/Delivery/SDSSalesSubscribers.Codeunit.al` |
| `50523` | Codeunit | `SDS Delivery Processor` | `Codeunits/Delivery/SDSDeliveryProcessor.Codeunit.al` |
| `50524` | Codeunit | `SDS Process Delivery` | `Codeunits/Delivery/SDSProcessDelivery.Codeunit.al` |
| `50525` | Codeunit | `SDS Sender Stub` | `Codeunits/Senders/SDSSenderStub.Codeunit.al` |
| `50526` | Codeunit | `SDS Sender Email` | `Codeunits/Senders/SDSSenderEmail.Codeunit.al` |
| `50527` | Codeunit | `SDS Expiry Check` | `Codeunits/Documents/SDSExpiryCheck.Codeunit.al` |
| `50528` | Codeunit | `SDS Install` | `Codeunits/Lifecycle/SDSInstall.Codeunit.al` |
| `50529` | Codeunit | `SDS Customer History` | `Codeunits/Documents/SDSCustomerHistory.Codeunit.al` |
| `50530` | Page | `SDS Document List` | `Pages/SDSDocumentList.Page.al` |
| `50531` | Page | `SDS Document Card` | `Pages/SDSDocumentCard.Page.al` |
| `50532` | Page | `SDS Delivery List` | `Pages/SDSDeliveryList.Page.al` |
| `50533` | Page | `SDS Delivery Card` | `Pages/SDSDeliveryCard.Page.al` |
| `50534` | Page | `SDS Delivery Lines` | `Pages/SDSDeliveryLines.Page.al` |
| `50535` | Page | `SDS Setup Card` | `Pages/SDSSetupCard.Page.al` |
| `50536` | PageExtension | `SDS Customer Card Ext` | `PageExt/SDSCustomerCardExt.PageExt.al` |
| `50537` | PageExtension | `SDS Item Card Ext` | `PageExt/SDSItemCardExt.PageExt.al` |
| `50538` | Codeunit | `SDS Storage Blob` | `Codeunits/Documents/SDSStorageBlob.Codeunit.al` |
| `50539` | Codeunit | `SDS Storage External` | `Codeunits/Documents/SDSStorageExternal.Codeunit.al` |
| `50540` | PermissionSet | `SDS ADMIN` | `Permissions/SDSAdmin.PermissionSet.al` |
| `50541` | PermissionSet | `SDS VIEW` | `Permissions/SDSView.PermissionSet.al` |
| `50542` | PermissionSet | `SDS USER` | `Permissions/SDSUser.PermissionSet.al` |

### Test & Debug Objects (`tests/`, `50550`–`50599`)

| ID | Type | Name | File |
| --- | --- | --- | ---
| `50550` | Codeunit | `SDS Test Library` | `Codeunits/SDSTestLibrary.Codeunit.al` |
| `50551` | Codeunit (Test) | `SDS Test Document` | `Codeunits/SDSTestDocument.Codeunit.al` |
| `50552` | Codeunit (Test) | `SDS Test Delivery` | `Codeunits/SDSTestDelivery.Codeunit.al` |
| `50553` | Codeunit (Test) | `SDS Test Processing` | `Codeunits/SDSTestProcessing.Codeunit.al` |
| `50554` | Codeunit (Test) | `SDS Test Expiry` | `Codeunits/SDSTestExpiry.Codeunit.al` |
| `50555` | Codeunit (Test) | `SDS Test Update` | `Codeunits/SDSTestUpdate.Codeunit.al` |
| `50556` | Codeunit (Test) | `SDS Test Permissions` | `Codeunits/SDSTestPermissions.Codeunit.al` |
| `50557` | Codeunit | `SDS Sender Failing` | `Codeunits/SDSSenderFailing.Codeunit.al` |
| `50558` | EnumExtension | `SDS Sender Type Test Ext` | `EnumExt/SDSSenderTypeTestExt.EnumExt.al` |
| `50559` | Codeunit (Test) | `SDS Test Storage` | `Codeunits/SDSTestStorage.Codeunit.al` |
| `50560` | Page | `SDS Demo Data` | `Pages/SDSDemoData.Page.al` |
| `50561` | Codeunit | `SDS Demo Data` | `Codeunits/SDSDemoData.Codeunit.al` |

---

## How to Build, Publish & Test

### 1. Prerequisites
- VS Code with the **AL Language** extension (`ms-dynamics-smb.al`) enabled.
- Access to a Business Central container/server (configured in `.vscode/launch.json`).

### 2. Download Symbols & Build
Open `sds-delivery.code-workspace` in VS Code and run `AL: Download Symbols` + `Ctrl+Shift+B` for `SdsDelivery` first, then `SdsDelivery.Test`. Or compile via CLI:
```powershell
$ext = Get-ChildItem "$env:USERPROFILE\.vscode\extensions\ms-dynamics-smb.al-*" | Select-Object -First 1 -ExpandProperty FullName
& "$ext\bin\alc.exe" /project:SdsDelivery /packagecachepath:SdsDelivery/.alpackages /out:"SdsDelivery.Test/.alpackages/Default Publisher_SDS Delivery_1.0.0.0.app"
& "$ext\bin\alc.exe" /project:SdsDelivery.Test /packagecachepath:SdsDelivery.Test/.alpackages /out:"SDS_Delivery_Test.app"
```

### 3. Publish to Business Central
- **Fast Run (no debugger)**: `Ctrl+F5`
- **Debug**: `F5`

### 4. Run Automated Tests
1. In Business Central, search (`Alt+Q`) for **AL Test Tool**.
2. Select **Get Test Codeunits** → choose the SDS test codeunits (`50551`–`50556`, `50559`).
3. Click **Run Tests**.

### 5. Seed Demo Data (Blank Company)
Search (`Alt+Q`) for **SDS Demo Data (Debug)** (`50560`) to:
- **Seed All Demo Data**: creates sample languages (`ENU`, `DEU`, `FRA`, `UKR`), items (`CHEM-001`..`CHEM-004`, `NONCHEM-001`), edge-case customers (`CUST-EN-OK`, `CUST-DE-OK`, `CUST-FALLBACK`, `CUST-NO-EMAIL`, `CUST-DISABLED`), and draft sales invoices (`SDS-DEMO-INV-1`..`4`).
- **Download Sample Dummy PDF**: generates a minimal valid PDF for upload testing.
- **Clear Demo Data**: removes demo items, customers, and unposted demo invoices.

### 6. CI / Build Artifacts (GitHub Actions)
[`.github/workflows/build.yml`](.github/workflows/build.yml) runs on every push/PR to `main` (and manual dispatch):
- Downloads official BC `29.1` symbols and AL compiler (`alc.exe` + `CodeCop`).
- Hardens `SdsDelivery/app.json` (`resourceExposurePolicy` set to `false`) during the CI build so source code is not exposed in the packaged `.app`.
- Compiles both `SdsDelivery` and `SdsDelivery.Test` and uploads the resulting `.app` files as the `sds-delivery-apps` workflow artifact.
