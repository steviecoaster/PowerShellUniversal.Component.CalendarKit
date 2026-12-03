if ($PSVersionTable.PSEdition -ne 'Core' -or (-not $IsWindows -and -not $IsLinux)) {
    throw 'CalendarKit requires PowerShell 7 or later on Windows or Linux.'
}
if ($IsLinux -and $PSVersionTable.PSVersion -lt [version]'7.2') {
    throw 'CalendarKit on Linux requires PowerShell 7.2 or later for Unix file permissions.'
}

$Script:AssetId = $null
if ('UniversalDashboard.Services.AssetService' -as [type]) {
    $assets = @(
        Get-ChildItem -Path $PSScriptRoot -Filter '*.js' -File
        Get-ChildItem -Path $PSScriptRoot -Filter '*.css' -File
    )
    $latestIndexJs = $assets |
        Where-Object { $_.Name -like 'index.*.bundle.js' } |
        Sort-Object LastWriteTime -Descending |
        Select-Object -First 1

    foreach ($asset in $assets) {
        $item = [UniversalDashboard.Services.AssetService]::Instance.RegisterAsset($asset.FullName)
        if ($latestIndexJs -and $asset.FullName -eq $latestIndexJs.FullName) {
            $Script:AssetId = $item
        }
    }
}

$privatePath = Join-Path $PSScriptRoot 'private'
$publicPath = Join-Path $PSScriptRoot 'public'
foreach ($directory in @($privatePath, $publicPath)) {
    if (-not (Test-Path -LiteralPath $directory -PathType Container)) {
        throw "CalendarKit function directory not found: $directory"
    }
    foreach ($file in Get-ChildItem -LiteralPath $directory -Filter '*.ps1' -File | Sort-Object Name) {
        . $file.FullName
    }
}

Protect-CalendarDatabaseDirectory
