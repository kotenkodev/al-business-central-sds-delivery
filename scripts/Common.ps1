#Requires -Version 5.1
# Shared helpers for the local scripts. Dot-source it: . (Join-Path $PSScriptRoot 'Common.ps1')

$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

# The container user is saved once per machine (Export-Clixml encrypts the password for the current Windows user).
# The container is shared with other projects, so a credential saved by one of them is used too.
$CredentialFiles = @(
    (Join-Path $env:LOCALAPPDATA 'MsdsDispatch/test-container-credential.xml'),
    (Join-Path $env:LOCALAPPDATA 'Lipnus/test-container-credential.xml')
)

function Get-MsdsApps {
    foreach ($folder in @('MSDS-Dispatch', 'MSDS-Dispatch.Test')) {
        $project = Join-Path $RepoRoot $folder
        $manifest = Get-Content -LiteralPath (Join-Path $project 'app.json') -Raw | ConvertFrom-Json
        @{
            Project   = $project
            Id        = $manifest.id
            Name      = $manifest.name
            Publisher = $manifest.publisher
            Version   = $manifest.version
        }
    }
}

function Get-AlCompiler {
    $compiler = Get-ChildItem (Join-Path $env:USERPROFILE '.vscode/extensions') -Directory -Filter 'ms-dynamics-smb.al-*' |
        Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'bin/alc.exe') } |
        Sort-Object { [version] ($_.Name -split '-' | Select-Object -Last 1) } -Descending |
        ForEach-Object { Join-Path $_.FullName 'bin/alc.exe' } |
        Select-Object -First 1
    if (-not $compiler) {
        throw 'Install the AL Language extension in VS Code to get alc.exe.'
    }
    $compiler
}

function Import-BcContainerHelper {
    Import-Module BcContainerHelper -WarningAction SilentlyContinue 6>$null | Out-Null
}

function Get-ContainerCredential {
    foreach ($file in $CredentialFiles) {
        if (Test-Path -LiteralPath $file) {
            return Import-Clixml -LiteralPath $file
        }
    }
    $credential = Get-Credential -Message 'User of the local BC container'
    New-Item -ItemType Directory -Path (Split-Path $CredentialFiles[0]) -Force | Out-Null
    $credential | Export-Clixml -LiteralPath $CredentialFiles[0]
    $credential
}
