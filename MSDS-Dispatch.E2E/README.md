# MSDS Dispatch browser tests

Recordings in `recordings/` run in Chromium against the local Business Central container `test` through [BC Replay](https://www.npmjs.com/package/@microsoft/bc-replay). The `# start:` header supplies the page and any extra URL parameters.

## Setup

Publish MSDS-Dispatch to the container using `scripts/Update-Local.ps1` from the repository root. The runner uses the same local container credentials as the AL test scripts. The account needs access to MSDS Setup and the `PAGESCRIPTING - PLAY` permission set or equivalent.

From `MSDS-Dispatch.E2E`, install the dependencies and run the tests:

```powershell
npm.cmd ci
npm.cmd run e2e
```

Run a particular recording with a visible browser:

```powershell
npm.cmd run e2e -- -Tests recordings/00-smoke.yml -Headed
```

The runner uses the account's default company. Pass `-CompanyName 'Company name'` after `--` to select another company.

`00-smoke.yml` starts on MSDS Setup and checks that **Warning Days** is 30. Run it in a test company with the default warning period. The report is at `results/00-smoke/playwright-report/index.html`.