#Requires -Version 5.1
# Publishes both apps to the local Docker container 'test' (Update-Local.ps1), then runs the tests there
# (Test-Local.ps1). Exits with 1 when the publish fails or any test fails. Local only.
# -Brief writes the publish and test output to .dist/local/logs and prints only the result.
param(
    [string] $TestCodeunit = '*',
    [string] $TestFunction = '*',
    [switch] $Brief
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')

$logDir = Join-Path $RepoRoot '.dist/local/logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null

# BcContainerHelper writes past the PowerShell streams, so in brief mode each step runs in its own process with its
# output in a log; only the summary lines of the test run are shown.
function Invoke-Step([string] $Name, [string[]] $Arguments = @()) {
    $script = Join-Path $PSScriptRoot "$Name.ps1"
    $log = Join-Path $logDir "$Name.log"
    if ($Brief) {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script @Arguments > $log 2>&1
        Get-Content -LiteralPath $log | Where-Object { $_ -match '^(\[FAIL\]|TOTAL:)' } | Write-Host
    } else {
        & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script @Arguments
    }
    if ($LASTEXITCODE -ne 0) {
        Write-Host "$Name failed (exit code $LASTEXITCODE)." -ForegroundColor Red
        if ($Brief) {
            Get-Content -LiteralPath $log -Tail 20 | ForEach-Object { Write-Host "  $_" -ForegroundColor Gray }
            Write-Host "Log: $log" -ForegroundColor DarkGray
        }
        exit 1
    }
}

Invoke-Step 'Update-Local'
if ($Brief) {
    Write-Host 'Publish: OK' -ForegroundColor Green
}
Invoke-Step 'Test-Local' @('-TestCodeunit', $TestCodeunit, '-TestFunction', $TestFunction)
exit 0
