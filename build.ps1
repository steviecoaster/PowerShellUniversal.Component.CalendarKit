[CmdletBinding()]
param(
    [Parameter()]
    [string]$OutputPath = (Join-Path $PSScriptRoot 'output\PowerShellUniversal.Component.CalendarKit')
)

$ErrorActionPreference = 'Stop'
$moduleName = 'PowerShellUniversal.Component.CalendarKit'
$modulePath = Join-Path $PSScriptRoot $moduleName
$OutputPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)
$OutputPath = [System.IO.Path]::GetFullPath($OutputPath).TrimEnd('\', '/')
foreach ($sourcePath in @($PSScriptRoot, $modulePath)) {
    $sourcePath = [System.IO.Path]::GetFullPath($sourcePath)
    if ($sourcePath -eq $OutputPath -or
        $sourcePath.StartsWith($OutputPath + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw 'OutputPath must not be the repository, module source, or a parent of either.'
    }
}
if ($OutputPath.StartsWith($modulePath + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw 'OutputPath must not be inside the module source.'
}
$repositoryOutput = Join-Path $PSScriptRoot 'output'
if ($OutputPath.StartsWith($PSScriptRoot + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase) -and
    -not $OutputPath.StartsWith($repositoryOutput + [System.IO.Path]::DirectorySeparatorChar, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw 'OutputPath inside the repository must be a module directory under output.'
}

Push-Location $PSScriptRoot
try {
    Write-Host 'Building component bundle...' -ForegroundColor Cyan
    npm run build
    if ($LASTEXITCODE -ne 0) {
        throw "Webpack build failed with exit code $LASTEXITCODE."
    }

    $bundle = Get-ChildItem -LiteralPath (Join-Path $PSScriptRoot 'dist') -Filter 'index.*.bundle.js' -File |
        Select-Object -First 1
    if (-not $bundle) {
        throw 'Webpack did not produce a production bundle in dist.'
    }
    $calendarKitLicense = Join-Path $PSScriptRoot 'node_modules\calendarkit-pro\LICENSE'
    if (-not (Test-Path -LiteralPath $calendarKitLicense -PathType Leaf)) {
        throw 'CalendarKit Pro LICENSE is missing. Do not distribute the bundle without its upstream notice.'
    }
    Copy-Item -LiteralPath $calendarKitLicense -Destination (Join-Path $PSScriptRoot 'dist\CalendarKit-Pro-LICENSE.txt') -Force
    $null = New-Item -Path $OutputPath -ItemType Directory -Force
    foreach ($folder in @('public', 'private', '.universal')) {
        $source = Join-Path $modulePath $folder
        $destination = Join-Path $OutputPath $folder
        $null = New-Item -Path $destination -ItemType Directory -Force
        $sourceFiles = @(Get-ChildItem -LiteralPath $source -File)
        $extraFiles = @(Get-ChildItem -LiteralPath $destination -File |
            Where-Object { $_.Name -notin $sourceFiles.Name })
        if ($extraFiles.Count -gt 0) {
            throw "Unexpected files in ${destination}: $($extraFiles.Name -join ', '). Remove obsolete build files before packaging."
        }
        $sourceFiles | Copy-Item -Destination $destination -Force
    }
    Copy-Item -Path (Join-Path $modulePath "$moduleName.ps*1") -Destination $OutputPath -Force
    Get-ChildItem -LiteralPath $modulePath -Filter '*.ps1' -File |
        Copy-Item -Destination $OutputPath -Force
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'LICENSE') -Destination $OutputPath -Force
    Get-ChildItem -LiteralPath $OutputPath -File |
        Where-Object { $_.Name -like 'index.*.bundle.js' -or $_.Name -like 'index.*.bundle.js.LICENSE.txt' } |
        Remove-Item -Force
    Copy-Item -Path (Join-Path $PSScriptRoot 'dist\*') -Destination $OutputPath -Force

    $null = Test-ModuleManifest -Path (Join-Path $OutputPath "$moduleName.psd1")
    Write-Host "Build complete: $OutputPath" -ForegroundColor Green
} finally {
    Pop-Location
}
