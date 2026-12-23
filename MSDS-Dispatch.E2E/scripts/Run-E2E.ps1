#Requires -Version 5.1
param(
    [string] $Tests = 'recordings/*.yml',
    [string] $CompanyName,
    [switch] $Headed
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$repoRoot = Split-Path -Parent $root
. (Join-Path $repoRoot 'scripts/Common.ps1')

$replay = Join-Path $root 'node_modules/@microsoft/bc-replay/Replay.ps1'
if (-not (Test-Path -LiteralPath $replay)) {
    throw 'Run npm ci first.'
}

$credential = Get-ContainerCredential
Set-Alias npx npx.cmd
$env:MSDS_E2E_USER = $credential.UserName
$env:MSDS_E2E_PASSWORD = $credential.GetNetworkCredential().Password

Push-Location $root
try {
    $recordings = @(Get-ChildItem -Path $Tests -File | Sort-Object Name)
    if ($recordings.Count -eq 0) {
        throw "No recordings match $Tests."
    }

    foreach ($recording in $recordings) {
        $header = Select-String -LiteralPath $recording.FullName -Pattern '^#\s*start:\s*(.+)$' |
            Select-Object -First 1
        if (-not $header) {
            throw "$($recording.Name) has no '# start:' line."
        }

        $startAddress = "http://test/BC/?tenant=default&$($header.Matches[0].Groups[1].Value.Trim())"
        if ($CompanyName) {
            $startAddress += "&company=$([uri]::EscapeDataString($CompanyName))"
        }

        $resultDir = Join-Path $root "results/$($recording.BaseName)"
        New-Item -ItemType Directory -Path $resultDir -Force | Out-Null

        & $replay -Tests $recording.FullName -StartAddress $startAddress -Headed:$Headed `
            -Authentication UserPassword -UserNameKey MSDS_E2E_USER `
            -PasswordKey MSDS_E2E_PASSWORD -ResultDir $resultDir
    }
} finally {
    Pop-Location
    Remove-Item Env:MSDS_E2E_USER, Env:MSDS_E2E_PASSWORD
}