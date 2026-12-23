# SDS Dispatch

A Business Central AL extension (runtime `18.0`, BC `29.1`) that manages Safety Data Sheets (SDS) for chemical items,
queues them for customers when a sales invoice is posted, sends them in the background, and sends a new SDS version to
the customers who bought the item in the last 12 months.

## Repository layout

```text
al-bc-msds/
├─ MSDS-Dispatch/          main app "SDS-Dispatch"
│  └─ src/
│     ├─ Dispatch/         dispatch queue, posting subscriber, processor, customer extension
│     ├─ Documents/        SDS documents, activation, expiry check, item extension
│     ├─ Senders/          "SDS Sender" interface and the email sender
│     ├─ Storage/          "SDS File Storage" interface: BC blob, Azure Blob, external stub
│     ├─ Setup/            setup table and page, install, telemetry, retention policy
│     ├─ Permissions/      SDS ADMIN, SDS USER, SDS VIEW
│     └─ RoleCenter/       cues on the Business Manager role center
├─ MSDS-Dispatch.Test/     test app "SDS-Dispatch-Test"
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
| SDS-Dispatch | `b9d0ac96-b939-485d-b7f8-cff87471cb2a` | `50500`–`50549` | Cloud | — |
| SDS-Dispatch-Test | `0106d1ce-115e-4a27-93ea-035ed1ac4b84` | `50550`–`50599` | OnPrem | SDS-Dispatch, Library Assert, Application Test Library |

## Business flow

1. **SDS documents.** A document belongs to one item and one language. It starts as `Draft`; the PDF is uploaded and
   **Activate** makes it `Active`. The previous `Active` or `Expired` document for the same item and language becomes
   `Superseded`. Only one document per item and language can be `Active`.
2. **Posting a sales invoice.** The subscriber on `Sales-Post.OnAfterPostSalesDoc` creates one `SDS Dispatch`
   (reason `Invoice`) with a line per unique item that has `SDS Required`. Nothing is created when SDS dispatch is off
   in the setup or for the customer. A missing recipient email or a missing active SDS marks the dispatch `Failed`;
   the invoice is never blocked or rolled back.
3. **Sending.** The job queue runs `SDS Dispatch Processor` every 5 minutes. Each `Queued` dispatch is sent in its own
   transaction through the `SDS Sender` interface. A failure retries after 5, 10, 15… minutes until `Max Retries`, then
   the dispatch is `Failed`. **Retry** on the dispatch list re-checks the email and documents and queues it again.
4. **New version.** Activating a document that replaces an earlier one queues an `Update` dispatch for every customer
   who bought the item in the last 12 months and whose language resolves to the new document. Queued or failed
   updates for the replaced document are marked `Skipped`.
5. **Expiry.** A daily job (`SDS Expiry Check`) sets `Active` documents whose `Valid Until` has passed to `Expired`.
   Expired documents are not sent.

Language fallback: a dispatch uses the document in the customer's (or invoice's) language, and falls back to
`Default Language Code` from the setup.

## Design decisions

- **Sending is asynchronous.** Posting only writes the queue; email is sent by the job queue, so a mail failure cannot
  break posting and a rolled-back posting sends nothing.
- **Interfaces for transport and storage.** `SDS Sender Type` and `SDS Storage Type` are extensible enums that
  implement `SDS Sender` and `SDS File Storage`. Each document keeps its own storage type, so existing files stay
  readable after the setup changes.
- **Dispatch lines are snapshots.** A line stores the document entry, version and file name it was created with, so
  the dispatch log stays accurate after newer versions are activated.
- **Integration events.** `OnBeforeCreateInvoiceDispatch` (can skip creation), `OnAfterDispatchSent` and
  `OnAfterDispatchFailed`.
- **Telemetry** for sent, retried and permanently failed dispatches (`SDS-0001`…`SDS-0003`), and a retention policy
  for sent and skipped dispatches (1 year).

## Objects

### SDS-Dispatch (`MSDS-Dispatch/src`)

| ID | Type | Name | File |
| --- | --- | --- | --- |
| `50500` | Table | SDS Setup | `Setup/SDSSetup.Table.al` |
| `50501` | Table | SDS Document | `Documents/SDSDocument.Table.al` |
| `50502` | Table | SDS Dispatch | `Dispatch/SDSDispatch.Table.al` |
| `50503` | Table | SDS Dispatch Line | `Dispatch/SDSDispatchLine.Table.al` |
| `50504` | Table | SDS Activities Cue | `RoleCenter/SDSActivitiesCue.Table.al` |
| `50504` | TableExtension | SDS Customer Ext | `Dispatch/SDSCustomerExt.TableExt.al` |
| `50505` | TableExtension | SDS Item Ext | `Documents/SDSItemExt.TableExt.al` |
| `50506` | Enum | SDS Document Status | `Documents/SDSDocumentStatus.Enum.al` |
| `50507` | Enum | SDS Dispatch Status | `Dispatch/SDSDispatchStatus.Enum.al` |
| `50508` | Enum | SDS Dispatch Reason | `Dispatch/SDSDispatchReason.Enum.al` |
| `50509` | Enum | SDS Line Status | `Dispatch/SDSLineStatus.Enum.al` |
| `50510` | Enum | SDS Sender Type | `Senders/SDSSenderType.Enum.al` |
| `50511` | Enum | SDS Storage Type | `Storage/SDSStorageType.Enum.al` |
| — | Interface | SDS Sender | `Senders/SDSSender.Interface.al` |
| — | Interface | SDS File Storage | `Storage/SDSFileStorage.Interface.al` |
| `50520` | Codeunit | SDS Document Mgt | `Documents/SDSDocumentMgt.Codeunit.al` |
| `50521` | Codeunit | SDS Dispatch Mgt | `Dispatch/SDSDispatchMgt.Codeunit.al` |
| `50522` | Codeunit | SDS Sales Subscribers | `Dispatch/SDSSalesSubscribers.Codeunit.al` |
| `50523` | Codeunit | SDS Dispatch Processor | `Dispatch/SDSDispatchProcessor.Codeunit.al` |
| `50524` | Codeunit | SDS Process Dispatch | `Dispatch/SDSProcessDispatch.Codeunit.al` |
| `50526` | Codeunit | SDS Sender Email | `Senders/SDSSenderEmail.Codeunit.al` |
| `50527` | Codeunit | SDS Expiry Check | `Documents/SDSExpiryCheck.Codeunit.al` |
| `50528` | Codeunit | SDS Install | `Setup/SDSInstall.Codeunit.al` |
| `50529` | Codeunit | SDS Customer History | `Documents/SDSCustomerHistory.Codeunit.al` |
| `50530` | Page | SDS Document List | `Documents/SDSDocumentList.Page.al` |
| `50531` | Page | SDS Document Card | `Documents/SDSDocumentCard.Page.al` |
| `50532` | Page | SDS Dispatch List | `Dispatch/SDSDispatchList.Page.al` |
| `50533` | Page | SDS Dispatch Card | `Dispatch/SDSDispatchCard.Page.al` |
| `50534` | Page | SDS Dispatch Lines | `Dispatch/SDSDispatchLines.Page.al` |
| `50535` | Page | SDS Setup Card | `Setup/SDSSetupCard.Page.al` |
| `50536` | PageExtension | SDS Customer Card Ext | `Dispatch/SDSCustomerCardExt.PageExt.al` |
| `50537` | PageExtension | SDS Item Card Ext | `Documents/SDSItemCardExt.PageExt.al` |
| `50538` | Codeunit | SDS Storage Blob | `Storage/SDSStorageBlob.Codeunit.al` |
| `50539` | Codeunit | SDS Storage External | `Storage/SDSStorageExternal.Codeunit.al` |
| `50540` | PermissionSet | SDS ADMIN | `Permissions/SDSAdmin.PermissionSet.al` |
| `50541` | PermissionSet | SDS VIEW | `Permissions/SDSView.PermissionSet.al` |
| `50542` | PermissionSet | SDS USER | `Permissions/SDSUser.PermissionSet.al` |
| `50543` | Page | SDS Activities | `RoleCenter/SDSActivities.Page.al` |
| `50544` | PageExtension | SDS Business Mgr RC Ext | `RoleCenter/SDSBusinessMgrRCExt.PageExt.al` |
| `50546` | Codeunit | SDS Storage Azure Blob | `Storage/SDSStorageAzureBlob.Codeunit.al` |
| `50547` | Codeunit | SDS Telemetry | `Setup/SDSTelemetry.Codeunit.al` |
| `50549` | Codeunit | SDS Retention Policy | `Setup/SDSRetentionPolicy.Codeunit.al` |

### SDS-Dispatch-Test (`MSDS-Dispatch.Test/src`)

| ID | Type | Name | File |
| --- | --- | --- | --- |
| `50550` | Codeunit | SDS Test Library | `Tests/SDSTestLibrary.Codeunit.al` |
| `50551` | Codeunit (Test) | SDS Test Document | `Tests/SDSTestDocument.Codeunit.al` |
| `50552` | Codeunit (Test) | SDS Test Dispatch | `Tests/SDSTestDispatch.Codeunit.al` |
| `50553` | Codeunit (Test) | SDS Test Processing | `Tests/SDSTestProcessing.Codeunit.al` |
| `50554` | Codeunit (Test) | SDS Test Expiry | `Tests/SDSTestExpiry.Codeunit.al` |
| `50555` | Codeunit (Test) | SDS Test Update | `Tests/SDSTestUpdate.Codeunit.al` |
| `50556` | Codeunit (Test) | SDS Test Permissions | `Tests/SDSTestPermissions.Codeunit.al` |
| `50557` | Codeunit | SDS Sender Failing | `Doubles/SDSSenderFailing.Codeunit.al` |
| `50558` | EnumExtension | SDS Sender Type Test Ext | `Doubles/SDSSenderTypeTestExt.EnumExt.al` |
| `50559` | Codeunit (Test) | SDS Test Storage | `Tests/SDSTestStorage.Codeunit.al` |
| `50560` | Codeunit | SDS Event Mock Subscriber | `Doubles/SDSEventMockSubscriber.Codeunit.al` |
| `50560` | Page | SDS Demo Data | `Demo/SDSDemoData.Page.al` |
| `50561` | Codeunit | SDS Demo Data | `Demo/SDSDemoData.Codeunit.al` |
| `50562` | Codeunit | SDS Sender Stub | `Doubles/SDSSenderStub.Codeunit.al` |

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
`%LOCALAPPDATA%\SdsDispatch\test-container-credential.xml` (encrypted for the current Windows user).

The scripts are for the local container only. Build output goes to `.dist/` (ignored by git).

### From VS Code

Open `msds-dispatch.code-workspace`. Publish with `F5` (debug) or `Ctrl+F5`, main app first. Tests can also be run
from the **AL Test Tool** page in BC (codeunits `50551`–`50556`, `50559`).

### Demo data

The page **SDS Demo Data (Debug)** (`50560`, test app) seeds languages, items `CHEM-001`…`CHEM-004` and
`NONCHEM-001`, edge-case customers (`CUST-EN-OK`, `CUST-DE-OK`, `CUST-FALLBACK`, `CUST-NO-EMAIL`, `CUST-DISABLED`)
and draft invoices `SDS-DEMO-INV-1`…`4`. It can also download a sample PDF and clear the demo data again.

## CI

The repository uses [AL-Go for GitHub](https://github.com/microsoft/AL-Go). `.AL-Go/settings.json` lists
`MSDS-Dispatch` as the app folder and `MSDS-Dispatch.Test` as the test folder; the workflows are in `.github/workflows`.
`CICD.yaml` builds and tests on push to `main`, `release/*` and `feature/*`; `PullRequestHandler.yaml` does it for
pull requests to `main`.
