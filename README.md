# MSDS Dispatch

A Business Central AL extension (runtime `18.0`, BC `29.1`) that manages Material Safety Data Sheets (MSDS) for chemical items,
queues them for customers when a sales invoice is posted, sends them in the background, and sends a new MSDS version to
the customers who bought the item in the last 12 months.

## Repository layout

```text
al-bc-msds/
├─ MSDS-Dispatch/          main app "MSDS-Dispatch"
│  └─ src/
│     ├─ Dispatch/         dispatch queue, posting subscriber, processor, customer extension
│     ├─ Documents/        MSDS documents, activation, expiry check, item extension
│     ├─ Senders/          "MSDS Sender" interface and the email sender
│     ├─ Storage/          "MSDS File Storage" interface: BC blob, Azure Blob, external stub
│     ├─ Setup/            setup table and page, install, telemetry, retention policy
│     ├─ Permissions/      MSDS ADMIN, MSDS USER, MSDS VIEW
│     └─ RoleCenter/       cues on the Business Manager role center
├─ MSDS-Dispatch.Test/     test app "MSDS-Dispatch-Test"
│  └─ src/
│     ├─ Tests/            test codeunits and the test library
│     ├─ Doubles/          sender stubs, event subscriber mock
│     └─ Demo/             demo data page and codeunit
├─ scripts/                local build, publish and test against the Docker container
├─ .AL-Go/, .github/       AL-Go for GitHub CI/CD
├─ docker-compose.yml      Azurite (local Azure Blob emulator) on port 10000
└─ msds-dispatch.code-workspace
```

| App | ID | ID range | Target | Depends on |
| --- | --- | --- | --- | --- |
| MSDS-Dispatch | `b9d0ac96-b939-485d-b7f8-cff87471cb2a` | `50500`–`50549` | Cloud | — |
| MSDS-Dispatch-Test | `0106d1ce-115e-4a27-93ea-035ed1ac4b84` | `50550`–`50599` | OnPrem | MSDS-Dispatch, Library Assert, Application Test Library |

## Business flow

1. **MSDS documents.** A document belongs to one item and one language. It starts as `Draft`; the PDF is uploaded and
   **Activate** makes it `Active`. The previous `Active` or `Expired` document for the same item and language becomes
   `Superseded`. Only one document per item and language can be `Active`.
2. **Posting a sales invoice.** The subscriber on `Sales-Post.OnAfterPostSalesDoc` creates one `MSDS Dispatch`
   (reason `Invoice`) with a line per unique item that has `MSDS Required`. Nothing is created when MSDS dispatch is off
   in the setup or for the customer. A missing recipient email or a missing active MSDS marks the dispatch `Failed`;
   the invoice is never blocked or rolled back.
3. **Sending.** The job queue runs `MSDS Dispatch Processor` every 5 minutes. Each `Queued` dispatch is sent in its own
   transaction through the `MSDS Sender` interface. A failure retries after 5, 10, 15… minutes until `Max Retries`, then
   the dispatch is `Failed`. **Retry** on the dispatch list re-checks the email and documents and queues it again.
4. **New version.** Activating a document that replaces an earlier one queues an `Update` dispatch for every customer
   who bought the item in the last 12 months and whose language resolves to the new document. Queued or failed
   updates for the replaced document are marked `Skipped`.
5. **Expiry.** A daily job (`MSDS Expiry Check`) sets `Active` documents whose `Valid Until` has passed to `Expired`.
   Expired documents are not sent.

Language fallback: a dispatch uses the document in the customer's (or invoice's) language, and falls back to
`Default Language Code` from the setup.

## Design decisions

- **Sending is asynchronous.** Posting only writes the queue; email is sent by the job queue, so a mail failure cannot
  break posting and a rolled-back posting sends nothing.
- **Interfaces for transport and storage.** `MSDS Sender Type` and `MSDS Storage Type` are extensible enums that
  implement `MSDS Sender` and `MSDS File Storage`. Each document keeps its own storage type, so existing files stay
  readable after the setup changes.
- **Dispatch lines are snapshots.** A line stores the document entry, version and file name it was created with, so
  the dispatch log stays accurate after newer versions are activated.
- **Integration events.** `OnBeforeCreateInvoiceDispatch` (can skip creation), `OnAfterDispatchSent` and
  `OnAfterDispatchFailed`.
- **Telemetry** for sent, retried and permanently failed dispatches (`MSDS-0001`…`MSDS-0003`), and a retention policy
  for sent and skipped dispatches (1 year).

## Objects

### MSDS-Dispatch (`MSDS-Dispatch/src`)

| ID | Type | Name | File |
| --- | --- | --- | --- |
| `50500` | Table | MSDS Setup | `Setup/MSDSSetup.Table.al` |
| `50501` | Table | MSDS Document | `Documents/MSDSDocument.Table.al` |
| `50502` | Table | MSDS Dispatch | `Dispatch/MSDSDispatch.Table.al` |
| `50503` | Table | MSDS Dispatch Line | `Dispatch/MSDSDispatchLine.Table.al` |
| `50504` | Table | MSDS Activities Cue | `RoleCenter/MSDSActivitiesCue.Table.al` |
| `50504` | TableExtension | MSDS Customer Ext | `Dispatch/MSDSCustomerExt.TableExt.al` |
| `50505` | TableExtension | MSDS Item Ext | `Documents/MSDSItemExt.TableExt.al` |
| `50506` | Enum | MSDS Document Status | `Documents/MSDSDocumentStatus.Enum.al` |
| `50507` | Enum | MSDS Dispatch Status | `Dispatch/MSDSDispatchStatus.Enum.al` |
| `50508` | Enum | MSDS Dispatch Reason | `Dispatch/MSDSDispatchReason.Enum.al` |
| `50509` | Enum | MSDS Line Status | `Dispatch/MSDSLineStatus.Enum.al` |
| `50510` | Enum | MSDS Sender Type | `Senders/MSDSSenderType.Enum.al` |
| `50511` | Enum | MSDS Storage Type | `Storage/MSDSStorageType.Enum.al` |
| — | Interface | MSDS Sender | `Senders/MSDSSender.Interface.al` |
| — | Interface | MSDS File Storage | `Storage/MSDSFileStorage.Interface.al` |
| `50520` | Codeunit | MSDS Document Mgt | `Documents/MSDSDocumentMgt.Codeunit.al` |
| `50521` | Codeunit | MSDS Dispatch Mgt | `Dispatch/MSDSDispatchMgt.Codeunit.al` |
| `50522` | Codeunit | MSDS Sales Subscribers | `Dispatch/MSDSSalesSubscribers.Codeunit.al` |
| `50523` | Codeunit | MSDS Dispatch Processor | `Dispatch/MSDSDispatchProcessor.Codeunit.al` |
| `50524` | Codeunit | MSDS Process Dispatch | `Dispatch/MSDSProcessDispatch.Codeunit.al` |
| `50526` | Codeunit | MSDS Sender Email | `Senders/MSDSSenderEmail.Codeunit.al` |
| `50527` | Codeunit | MSDS Expiry Check | `Documents/MSDSExpiryCheck.Codeunit.al` |
| `50528` | Codeunit | MSDS Install | `Setup/MSDSInstall.Codeunit.al` |
| `50529` | Codeunit | MSDS Customer History | `Documents/MSDSCustomerHistory.Codeunit.al` |
| `50530` | Page | MSDS Document List | `Documents/MSDSDocumentList.Page.al` |
| `50531` | Page | MSDS Document Card | `Documents/MSDSDocumentCard.Page.al` |
| `50532` | Page | MSDS Dispatch List | `Dispatch/MSDSDispatchList.Page.al` |
| `50533` | Page | MSDS Dispatch Card | `Dispatch/MSDSDispatchCard.Page.al` |
| `50534` | Page | MSDS Dispatch Lines | `Dispatch/MSDSDispatchLines.Page.al` |
| `50535` | Page | MSDS Setup Card | `Setup/MSDSSetupCard.Page.al` |
| `50536` | PageExtension | MSDS Customer Card Ext | `Dispatch/MSDSCustomerCardExt.PageExt.al` |
| `50537` | PageExtension | MSDS Item Card Ext | `Documents/MSDSItemCardExt.PageExt.al` |
| `50538` | Codeunit | MSDS Storage Blob | `Storage/MSDSStorageBlob.Codeunit.al` |
| `50539` | Codeunit | MSDS Storage External | `Storage/MSDSStorageExternal.Codeunit.al` |
| `50540` | PermissionSet | MSDS ADMIN | `Permissions/MSDSAdmin.PermissionSet.al` |
| `50541` | PermissionSet | MSDS VIEW | `Permissions/MSDSView.PermissionSet.al` |
| `50542` | PermissionSet | MSDS USER | `Permissions/MSDSUser.PermissionSet.al` |
| `50543` | Page | MSDS Activities | `RoleCenter/MSDSActivities.Page.al` |
| `50544` | PageExtension | MSDS Business Mgr RC Ext | `RoleCenter/MSDSBusinessMgrRCExt.PageExt.al` |
| `50546` | Codeunit | MSDS Storage Azure Blob | `Storage/MSDSStorageAzureBlob.Codeunit.al` |
| `50547` | Codeunit | MSDS Telemetry | `Setup/MSDSTelemetry.Codeunit.al` |
| `50549` | Codeunit | MSDS Retention Policy | `Setup/MSDSRetentionPolicy.Codeunit.al` |

### MSDS-Dispatch-Test (`MSDS-Dispatch.Test/src`)

| ID | Type | Name | File |
| --- | --- | --- | --- |
| `50550` | Codeunit | MSDS Test Library | `Tests/MSDSTestLibrary.Codeunit.al` |
| `50551` | Codeunit (Test) | MSDS Test Document | `Tests/MSDSTestDocument.Codeunit.al` |
| `50552` | Codeunit (Test) | MSDS Test Dispatch | `Tests/MSDSTestDispatch.Codeunit.al` |
| `50553` | Codeunit (Test) | MSDS Test Processing | `Tests/MSDSTestProcessing.Codeunit.al` |
| `50554` | Codeunit (Test) | MSDS Test Expiry | `Tests/MSDSTestExpiry.Codeunit.al` |
| `50555` | Codeunit (Test) | MSDS Test Update | `Tests/MSDSTestUpdate.Codeunit.al` |
| `50556` | Codeunit (Test) | MSDS Test Permissions | `Tests/MSDSTestPermissions.Codeunit.al` |
| `50557` | Codeunit | MSDS Sender Failing | `Doubles/MSDSSenderFailing.Codeunit.al` |
| `50558` | EnumExtension | MSDS Sender Type Test Ext | `Doubles/MSDSSenderTypeTestExt.EnumExt.al` |
| `50559` | Codeunit (Test) | MSDS Test Storage | `Tests/MSDSTestStorage.Codeunit.al` |
| `50560` | Codeunit | MSDS Event Mock Subscriber | `Doubles/MSDSEventMockSubscriber.Codeunit.al` |
| `50560` | Page | MSDS Demo Data | `Demo/MSDSDemoData.Page.al` |
| `50561` | Codeunit | MSDS Demo Data | `Demo/MSDSDemoData.Codeunit.al` |
| `50562` | Codeunit | MSDS Sender Stub | `Doubles/MSDSSenderStub.Codeunit.al` |

## Local development

### Prerequisites

- VS Code with the AL Language extension (`ms-dynamics-smb.al`).
- The local BC container `test` (tenant `default`, user name and password authentication), see `.vscode/launch.json`.
- PowerShell 5.1 with the `BcContainerHelper` module.
- Symbols in `MSDS-Dispatch/.alpackages` and `MSDS-Dispatch.Test/.alpackages` (**AL: Download Symbols** in each project).
- Optional: `docker compose up -d` starts Azurite for the Azure Blob storage type.

### Build, publish and test with the scripts

```powershell
# Build both apps and publish them to test/default (an already published version is replaced, schema ForceSync)
.\scripts\Update-Local.ps1

# Run the tests in the container; the xUnit report goes to .dist/local/test-results.xml
.\scripts\Test-Local.ps1
.\scripts\Test-Local.ps1 -TestCodeunit 50552 -TestFunction 'PostingTwice*'

# Both in one go; -Brief prints only the result and keeps the full output in .dist/local/logs
.\scripts\Update-And-Test-Local.ps1 -Brief
```

`Test-Local.ps1` needs the container user. It asks for it once and saves it to
`%LOCALAPPDATA%\MsdsDispatch\test-container-credential.xml` (encrypted for the current Windows user).

The scripts are for the local container only. Build output goes to `.dist/` (ignored by git).

### From VS Code

Open `msds-dispatch.code-workspace`. Publish with `F5` (debug) or `Ctrl+F5`, main app first. Tests can also be run
from the **AL Test Tool** page in BC (codeunits `50551`–`50556`, `50559`).

### Demo data

The page **MSDS Demo Data (Debug)** (`50560`, test app) seeds languages, items `CHEM-001`…`CHEM-004` and
`NONCHEM-001`, edge-case customers (`CUST-EN-OK`, `CUST-DE-OK`, `CUST-FALLBACK`, `CUST-NO-EMAIL`, `CUST-DISABLED`)
and draft invoices `MSDS-DEMO-INV-1`…`4`. It can also download a sample PDF and clear the demo data again.

## CI

The repository uses [AL-Go for GitHub](https://github.com/microsoft/AL-Go). `.AL-Go/settings.json` lists
`MSDS-Dispatch` as the app folder and `MSDS-Dispatch.Test` as the test folder; the workflows are in `.github/workflows`.
`CICD.yaml` builds and tests on push to `main`, `release/*` and `feature/*`; `PullRequestHandler.yaml` does it for
pull requests to `main`.
