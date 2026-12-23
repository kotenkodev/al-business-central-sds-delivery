#Requires -Version 5.1
# Builds MSDS-Dispatch and MSDS-Dispatch-Test and publishes both to the local Docker container 'test' (tenant default).
# A version that is already published is replaced; schema changes are applied with ForceSync, like the launch.json
# 'schemaUpdateMode'. Local only: never run it against a shared or production environment.
param(
    [string] $ContainerName = 'test',
    [string] $Tenant = 'default'
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Common.ps1')

function Build-AlApp($App, [string] $PackageCache) {
    Write-Host "Building $($App.Name) $($App.Version)."
    & $compiler "/project:$($App.Project)" "/packagecachepath:$PackageCache" "/out:$($App.File)"
    if ($LASTEXITCODE -ne 0) {
        throw "AL compilation failed for $($App.Name)."
    }
}

function Get-PublishedVersions($App) {
    @(Get-BcContainerAppInfo -containerName $ContainerName -tenant $Tenant -tenantSpecificProperties -sort None |
        Where-Object { [string] $_.AppId -eq [string] $App.Id })
}

$compiler = Get-AlCompiler
$apps = Get-MsdsApps
$mainApp, $testApp = $apps
$buildDir = Join-Path $RepoRoot '.dist/local'
$testCache = Join-Path $buildDir 'test-packages'
New-Item -ItemType Directory -Path $buildDir, $testCache -Force | Out-Null
foreach ($app in $apps) {
    $app.File = Join-Path $buildDir "$($app.Publisher)_$($app.Name)_$($app.Version).app"
}

# The test app is built against the main app from this build, not against an older copy in its .alpackages.
Build-AlApp $mainApp (Join-Path $mainApp.Project '.alpackages')
Get-ChildItem -LiteralPath $testCache -File -Filter '*.app' | Remove-Item
Get-ChildItem -LiteralPath (Join-Path $testApp.Project '.alpackages') -File -Filter '*.app' |
    Where-Object { $_.Name -notlike "$($mainApp.Publisher)_$($mainApp.Name)_*.app" } |
    Copy-Item -Destination $testCache
Copy-Item -LiteralPath $mainApp.File -Destination $testCache
Build-AlApp $testApp $testCache

Import-BcContainerHelper

# The test app depends on the main app, so it goes first when removing and last when publishing.
foreach ($app in @($testApp, $mainApp)) {
    foreach ($published in Get-PublishedVersions $app) {
        Write-Host "Removing $($app.Name) $($published.Version) from $ContainerName/$Tenant."
        UnPublish-BcContainerApp -containerName $ContainerName -tenant $Tenant -appName $published.Name -publisher $published.Publisher `
            -version ([string] $published.Version) -unInstall:([bool] $published.IsInstalled) -force
    }
}
foreach ($app in $apps) {
    Write-Host "Publishing $($app.Name) $($app.Version) to $ContainerName/$Tenant."
    Publish-BcContainerApp -containerName $ContainerName -tenant $Tenant -appFile $app.File -scope Tenant `
        -skipVerification -sync -syncMode ForceSync -install
}

foreach ($app in $apps) {
    $installed = @(Get-PublishedVersions $app | Where-Object { $_.IsInstalled })
    if ($installed.Count -ne 1) {
        throw "$($app.Name) is not installed on $ContainerName/$Tenant after publishing."
    }
}

# VS Code builds the test project against the main app in its .alpackages: keep that copy current.
$testSymbols = Join-Path $testApp.Project '.alpackages'
Get-ChildItem -LiteralPath $testSymbols -File -Filter "$($mainApp.Publisher)_$($mainApp.Name)_*.app" | Remove-Item
Copy-Item -LiteralPath $mainApp.File -Destination $testSymbols

Write-Host "$($mainApp.Name) and $($testApp.Name) are installed on $ContainerName/$Tenant." -ForegroundColor Green
