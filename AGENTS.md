# AGENTS.md

Instructions for coding agents working in this repository. `README.md` describes the business flow, the design and
every object; read it first. This file covers how to change the code safely.

## Apps

- `MSDS-Dispatch/`: the extension, IDs `50500`–`50549`, target Cloud.
- `MSDS-Dispatch.Test/`: its tests, IDs `50550`–`50599`, target OnPrem.
- `MSDS-Dispatch.E2E/`: browser tests with BC Replay against the same container (`npm.cmd run e2e`). A change to a
  page that a recording uses needs the recording updated.

Before adding an object, take a free ID from the object tables in `README.md`. Add the object to that table in the
same change.

## Commands

Run from the repository root, in PowerShell.

```powershell
# Build both apps, publish to the local container test/default (schema ForceSync) and run all tests
.\scripts\Update-And-Test-Local.ps1 -Brief

# Only some tests
.\scripts\Update-And-Test-Local.ps1 -TestCodeunit 50567
.\scripts\Test-Local.ps1 -TestCodeunit 50552 -TestFunction 'PostingTwice*'
```

The script build does not run the code analyzers. Run them with `alc.exe` from the AL extension
(`%USERPROFILE%\.vscode\extensions\ms-dynamics-smb.al-<version>\bin\win32\alc.exe`), passing `/project:`,
`/packagecachepath:<project>\.alpackages` and `/analyzer:` for `Microsoft.Dynamics.Nav.CodeCop.dll`,
`Microsoft.Dynamics.Nav.UICop.dll` and `Microsoft.Dynamics.Nav.PerTenantExtensionCop.dll` from the same `bin` folder.
The main app must have no warnings. The test app has one known error, `PTE0005` (its target is OnPrem); ignore it.

After a change to objects or texts, run these as well:

```powershell
python -I scripts/agent/permissionset.py   # after adding or renaming a table, page, codeunit, query or report
python -I scripts/agent/xlf_sync.py        # after a build that changed a caption, tooltip or label
python -I scripts/agent/xlf_sync.py map.json   # fill new Lithuanian targets from {"English": "Lietuviškai"}
```

`xlf_sync.py` exits with 1 while a unit has no translation. Every new text needs its `lt-LT` target. Reuse the terms
that the file already uses (for example `Revision Date` is `Redakcijos data`).

The local container is shared with the developer. If publishing fails with "in use" or the test run writes no
report, someone else is probably using the container: stop and ask instead of retrying.

## Done means

1. The build and all tests pass (`Update-And-Test-Local.ps1 -Brief`).
2. There are no analyzer warnings in the main app.
3. Permission sets are regenerated, and `xlf_sync.py` reports 0 untranslated units.
4. `README.md` is updated when the behaviour, an object or a command changes.
5. Every new behaviour has a test in the test app.

## Comments and file size

These rules apply to all code: AL, PowerShell and Python.

- Do not write a comment that repeats what the code says. Examples are `// Get the customer` above
  `Customer.Get(...)`, or a `<summary>` that only restates the procedure name. Write a comment only for what the code
  cannot show: why it is done this way, a rule from REACH or from the customer, or a BC behaviour that is not obvious.
- Keep every source file under 1,000 lines. When a codeunit or test codeunit gets close to that, split it by
  responsibility into a new object (as `MSDS Email Builder` was split from `MSDS Sender Email`) before you add more.
  Generated and translation files (`*.g.xlf`, `*.lt-LT.xlf`, `package-lock.json`) are exempt.

## AL conventions

- One object per file, named `<Name without spaces>.<Type>.al` (`MSDSEmailBuilder.Codeunit.al`), in the namespace
  of its folder (`MsdsDispatch.Dispatch`, `MsdsDispatch.Documents`, ...).
- Declare variables in this order: records first, then codeunits and other objects, then simple types (CodeCop AA0021).
  Name a temporary record variable with the `Temp` prefix (AA0073).
- Use `SetLoadFields` for every field that you read after `Get`, `Find` or `FindSet`, including fields that you only
  filter on and then read (AA0242).
- Every field and action on a page has a `ToolTip` that starts with "Specifies" (fields) or a verb (actions).
- Give every `Label` a `Comment`. Labels that must not be translated (formats, file names, technical text) use the
  `Tok` suffix and `Locked = true`. A format string for `StrSubstNo` must be a label (AA0217).
- Do not put an apostrophe in a label or tooltip. Rephrase the text instead.
- Never use a magic number for a filter group in a page. Use `SetLockedItemFilter` and `GetLockedItemNo` in
  `MSDS Document Mgt`, or a named procedure like them.
- Text from BC data that goes into the email HTML must go through `HtmlEncode` in `MSDS Email Builder`.
- New ways to send or to store files are new values of the extensible enums `MSDS Sender Type` and
  `MSDS Storage Type`, not branches in existing code.

## Tests

- Use `MSDS Test Library`. Do not build records by hand when a helper exists. Each test creates its own items and
  customers, with new numbers.
- `EnsureMSDSEnabled` and `ConfigureSender` (in `MSDS Test Processing`) reset the setup. A test that changes the
  setup must leave it enabled.
- Page tests use `TestPage` with `Trap()` and `Invoke()`. Do not rely on `RunPageLink` filters reaching a card
  opened from a list; pass values explicitly (see `MSDS Item Card Ext`).
- A test for an email checks the text that `MSDS Email Builder.Build` returns. It does not send mail.

## Data and schema

- Local schema changes are published with ForceSync, so a removed field or a renamed enum value does not fail
  locally. Before the app is installed anywhere with data, breaking changes need an upgrade codeunit instead.
- The Business Central MCP server is connected to the production company of the customer. It is **read only**:
  never call a write action.
- Do not commit customer data (exports such as `Customers*.xlsx`, PDFs from the customer).

## Git

- Commit the main app and the tests in separate commits. Use conventional prefixes:
  `feat:`, `fix:`, `perf:`, `refactor:`, `test:`, `chore:`, `docs:`.
- Do not add a `Co-Authored-By` line.
- Do not push unless asked.
- Leave files that you did not change out of your commits, for example local `.vscode` changes.
