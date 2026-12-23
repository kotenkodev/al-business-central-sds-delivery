#Requires -Version 5.1
# Runs the tests of MSDS-Dispatch-Test in the local Docker container 'test' (publish first with Update-Local.ps1).
# Writes an xUnit report to .dist/local/test-results.xml and exits with 1 when any test fails. Local only.
#   -TestCodeunit  codeunit ID or name filter, e.g. 50552 or 'MSDS Test Dispatch' (default: all codeunits of the app)
#   -TestFunction  test procedure filter, e.g. 'PostingTwice*' (default: all)
param(
    [string] $TestCodeunit = '*',
    [string] $TestFunction = '*',
    [string] $ContainerName = 'test',
    [string] $Tenant = 'default'
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')

$testApp = (Get-MsdsApps)[1]
$resultFile = Join-Path $RepoRoot '.dist/local/test-results.xml'
New-Item -ItemType Directory -Path (Split-Path $resultFile) -Force | Out-Null
if (Test-Path -LiteralPath $resultFile) {
    Remove-Item -LiteralPath $resultFile -Force
}

Import-BcContainerHelper
$credential = Get-ContainerCredential

# The report must be written to a folder the container shares with the host; it is copied to .dist afterwards.
$sharedResultFile = Join-Path $bcContainerHelperConfig.hostHelperFolder "Extensions/$ContainerName/msds-test-results.xml"
$runStartedAt = Get-Date

Run-TestsInBcContainer -containerName $ContainerName -tenant $Tenant -credential $credential `
    -extensionId $testApp.Id -testCodeunit $TestCodeunit -testFunction $TestFunction `
    -XUnitResultFileName $sharedResultFile -detailed | Out-Null

# An old report must not pass for this run's result.
$sharedReport = Get-Item -LiteralPath $sharedResultFile -ErrorAction SilentlyContinue
if (-not $sharedReport -or $sharedReport.LastWriteTime -lt $runStartedAt) {
    throw 'The test run did not write a new XML report.'
}
# The container owns the file, so it is copied, not moved.
Copy-Item -LiteralPath $sharedResultFile -Destination $resultFile -Force

[xml] $report = Get-Content -LiteralPath $resultFile -Raw
$total = 0; $failed = 0; $skipped = 0
foreach ($assembly in @($report.assemblies.assembly)) {
    $total += [int] $assembly.total
    $failed += [int] $assembly.failed
    $skipped += [int] $assembly.skipped
    foreach ($test in $assembly.SelectNodes('.//test[@result="Fail"]')) {
        Write-Host ("[FAIL] {0} :: {1}" -f $assembly.name, $test.method) -ForegroundColor Red
        $message = $test.SelectSingleNode('failure/message')
        if ($message) {
            $message.InnerText.Trim() -split "`r?`n" | Select-Object -First 5 | ForEach-Object { Write-Host "  $_" -ForegroundColor Yellow }
        }
    }
}
$color = if ($failed -gt 0) { 'Red' } else { 'Green' }
Write-Host ("TOTAL: {0} passed, {1} failed, {2} skipped ({3} total). Report: {4}" -f ($total - $failed - $skipped), $failed, $skipped, $total, $resultFile) -ForegroundColor $color

if ($failed -gt 0) {
    exit 1
}
exit 0
