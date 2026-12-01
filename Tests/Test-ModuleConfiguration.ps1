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
            '/calendarkit/events/:id' = 'GET,PUT,DELETE'
            '/calendarkit/calendars' = 'GET,POST'
            '/calendarkit/calendars/:calendarId' = 'GET,PUT,DELETE'
            '/calendarkit/calendars/:calendarId/events' = 'GET,POST'
            '/calendarkit/calendars/:calendarId/events/:id' = 'GET,PUT,DELETE'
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
