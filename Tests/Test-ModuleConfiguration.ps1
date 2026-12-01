$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$moduleName = 'PowerShellUniversal.Component.CalendarKit'

foreach ($directory in @((Join-Path $root $moduleName), (Join-Path $root "output\$moduleName"))) {
    & {
        param($directory)

        function New-PSURole {
            param($Name, $Description, $Policy, $Permission)
            if ($Name -ne 'CalendarKit' -or [string]::IsNullOrWhiteSpace($Description)) {
                throw 'Expected a described CalendarKit role.'
            }
            if ($PSBoundParameters.ContainsKey('Policy') -or $PSBoundParameters.ContainsKey('Permission')) {
                throw 'The module role must not assign membership or grant PSU administration permissions.'
            }
            $script:roleCount++
        }

        function New-PSUEndpoint {
            param($Url, $Method, [switch]$Authentication, $Endpoint)
            if (-not $Authentication -or $Endpoint -isnot [scriptblock]) {
                throw "Endpoint must require authentication and provide a handler: $Url"
            }
            $script:endpoints[$Url] = ($Method -join ',')
        }

        $script:roleCount = 0
        $script:endpoints = @{}
        . (Join-Path $directory '.universal\roles.ps1')
        . (Join-Path $directory '.universal\endpoints.ps1')
        if ($script:roleCount -ne 1) {
            throw 'Expected exactly one module role.'
        }
        $expected = @{
            '/calendarkit/events' = 'GET,POST'
            '/calendarkit/events/:id' = 'GET,PUT,PATCH,DELETE'
            '/calendarkit/calendars' = 'GET,POST'
            '/calendarkit/calendars/:calendarId' = 'GET,PUT,DELETE'
            '/calendarkit/calendars/:calendarId/events' = 'GET,POST'
            '/calendarkit/calendars/:calendarId/events/:id' = 'GET,PUT,PATCH,DELETE'
        }
        if ($script:endpoints.Count -ne $expected.Count) {
            throw 'Unexpected endpoint count.'
        }
        foreach ($url in $expected.Keys) {
            if ($script:endpoints[$url] -ne $expected[$url]) {
                throw "Unexpected methods for endpoint: $url"
            }
        }
    } $directory
    Write-Host "CalendarKit role and authenticated endpoint definitions verified: $directory"
}

$upstreamLicense = Get-Content -LiteralPath (Join-Path $root 'node_modules\calendarkit-pro\LICENSE') -Raw
foreach ($directory in @((Join-Path $root 'dist'), (Join-Path $root "output\$moduleName"))) {
    $packagedLicense = Get-Content -LiteralPath (Join-Path $directory 'CalendarKit-Pro-LICENSE.txt') -Raw
    if ($packagedLicense -cne $upstreamLicense) {
        throw "Packaged CalendarKit Pro license does not match the installed upstream notice: $directory"
    }
    Write-Host "CalendarKit Pro license verified: $directory"
}
