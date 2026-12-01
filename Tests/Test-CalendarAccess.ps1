$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $root 'PowerShellUniversal.Component.CalendarKit\PowerShellUniversal.Component.CalendarKit.psd1') -Force
$module = Get-Module PowerShellUniversal.Component.CalendarKit

$calendar = @{
    AllAuthenticatedView = $false
    AllAuthenticatedEdit = $false
    ViewUsers = @('calviewer')
    EditUsers = @('caleditor')
    ViewRoles = @('CalendarReaders')
    EditRoles = @('CalendarEditors')
}
$cases = @(
    @{ Identity = 'calviewer'; Roles = @(); Action = 'View'; Expected = $true }
    @{ Identity = 'calviewer'; Roles = @(); Action = 'Edit'; Expected = $false }
    @{ Identity = 'caleditor'; Roles = @(); Action = 'View'; Expected = $true }
    @{ Identity = 'caleditor'; Roles = @(); Action = 'Edit'; Expected = $true }
    @{ Identity = 'other'; Roles = @('CalendarReaders'); Action = 'View'; Expected = $true }
    @{ Identity = 'other'; Roles = @('CalendarReaders'); Action = 'Edit'; Expected = $false }
    @{ Identity = 'other'; Roles = @('CalendarEditors'); Action = 'Edit'; Expected = $true }
    @{ Identity = 'other'; Roles = @('CalendarEditors'); Action = 'View'; Expected = $true }
    @{ Identity = 'other'; Roles = @(); Action = 'View'; Expected = $false }
    @{ Identity = 'other'; Roles = @('CalendarKit'); Action = 'Manage'; Expected = $true }
    @{ Identity = 'other'; Roles = @('CalendarKitEnterprise'); Action = 'View'; Expected = $true }
    @{ Identity = 'other'; Roles = @('CalendarKitEnterprise'); Action = 'Edit'; Expected = $true }
    @{ Identity = 'other'; Roles = @('CalendarKitEnterprise'); Action = 'Manage'; Expected = $true }
    @{ Identity = ''; Roles = @('CalendarKitEnterprise'); Action = 'Manage'; Expected = $false }
    @{ Identity = 'other'; Roles = @('UnrelatedRole'); Action = 'Manage'; Expected = $false }
    @{ Identity = 'other'; Roles = @('Administrator'); Action = 'Manage'; Expected = $true }
    @{ Identity = 'caleditor'; Roles = @(); Action = 'Manage'; Expected = $false }
)

foreach ($case in $cases) {
    $actual = & $module {
        param($calendar, $case)
        Test-CalendarAccess -Calendar $calendar -Identity $case.Identity -Roles $case.Roles -Action $case.Action
    } $calendar $case
    if ($actual -ne $case.Expected) {
        throw "Unexpected access result for $($case.Identity), $($case.Action), roles $($case.Roles -join ',')."
    }
}
Write-Host 'Calendar access policy tests passed.'
