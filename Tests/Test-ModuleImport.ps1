$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$moduleName = 'PowerShellUniversal.Component.CalendarKit'
if (-not ('Endpoint' -as [type])) {
    Add-Type -TypeDefinition 'public class Endpoint {}'
}
$expectedCommands = @(
    'New-UDCalendarKit'
    'New-UDManagedCalendarKit'
    'Add-UDCalendarEvent'
    'Set-UDCalendarEvent'
    'Get-UDCalendarDatabasePath'
    'Invoke-UDCalendarApi'
    'Initialize-UDCalendarSqlite'
    'Get-UDCalendarEvent'
    'Save-UDCalendarEvent'
    'Remove-UDCalendarEvent'
    'Get-UDCalendar'
    'Save-UDCalendar'
    'Remove-UDCalendar'
    'Invoke-UDCalendarManagementApi'
)

foreach ($directory in @((Join-Path $root $moduleName), (Join-Path $root "output\$moduleName"))) {
    $modulePath = Join-Path $directory "$moduleName.psd1"
    $null = Test-ModuleManifest -Path $modulePath -ErrorAction Stop
    $scripts = @(
        Get-Item -LiteralPath (Join-Path $directory "$moduleName.psm1")
        Get-ChildItem -LiteralPath (Join-Path $directory 'public') -Filter '*.ps1' -File
        Get-ChildItem -LiteralPath (Join-Path $directory 'private') -Filter '*.ps1' -File
    )
    foreach ($script in $scripts) {
        $tokens = $null
        $parseErrors = $null
        $null = [System.Management.Automation.Language.Parser]::ParseFile(
            $script.FullName, [ref]$tokens, [ref]$parseErrors
        )
        if ($parseErrors.Count -gt 0) {
            throw "Parse errors in $($script.FullName):`n$($parseErrors -join "`n")"
        }
    }

    Remove-Module $moduleName -Force -ErrorAction SilentlyContinue
    try {
        $module = Import-Module $modulePath -Force -PassThru
        $actualCommands = @($module.ExportedFunctions.Keys)
        $missingCommands = @($expectedCommands | Where-Object { $_ -notin $actualCommands })
        if ($missingCommands.Count -gt 0) {
            throw "Missing exports in ${modulePath}: $($missingCommands -join ', ')"
        }
        $unexpectedCommands = @($actualCommands | Where-Object { $_ -notin $expectedCommands })
        if ($unexpectedCommands.Count -gt 0) {
            throw "Unexpected exports in ${modulePath}: $($unexpectedCommands -join ', ')"
        }
        foreach ($retiredCommand in @('New-UDCalendar', 'New-UDManagedCalendar')) {
            if (Test-Path -LiteralPath (Join-Path $directory "public\$retiredCommand.ps1")) {
                throw "Retired constructor is still packaged: $retiredCommand"
            }
        }
        foreach ($commandName in @('New-UDCalendarKit', 'New-UDManagedCalendarKit')) {
            $default = & $commandName -Id 'calendar-default'
            if ($default.readOnly -or $default.defaultView -ne 'week' -or
                $default.height -ne 720 -or $default.ContainsKey('views') -or
                $default.theme -ne 'app' -or $default.weekStartsOn -ne 0) {
                throw "$commandName changed the default display settings."
            }
            $readOnly = & $commandName -Id 'calendar-readonly' -ReadOnly -Height 320
            if (-not $readOnly.readOnly -or $readOnly.defaultView -ne 'week' -or $readOnly.height -ne 320) {
                throw "$commandName did not apply read-only display settings."
            }
            $custom = & $commandName -Id 'calendar-custom' -DefaultView 'MONTH' -Height 450 -WeekStartsOn 1
            if ($custom.defaultView -cne 'month' -or $custom.height -ne 450 -or $custom.weekStartsOn -ne 1) {
                throw "$commandName did not apply the default view and height."
            }
            if ((Get-Command $commandName).Parameters.ContainsKey('Views')) {
                throw "$commandName still exposes the unsupported Views parameter."
            }
        }
        $calendarKit = New-UDCalendarKit -Id 'calendar-kit-default'
        if ($calendarKit.type -ne 'ud-calendar-kit' -or
            $calendarKit.defaultView -ne 'week' -or $calendarKit.height -ne 720 -or
            $calendarKit.theme -ne 'app' -or $calendarKit.layout -ne 'classic' -or
            $calendarKit.language -ne 'en') {
            throw 'New-UDCalendarKit changed its default settings.'
        }
        $managedCalendarKit = New-UDManagedCalendarKit -Id 'managed-calendar-kit-default'
        if ($managedCalendarKit.type -ne 'ud-managed-calendar-kit' -or
            $managedCalendarKit.apiBase -ne '/calendarkit' -or
            $managedCalendarKit.defaultView -ne 'week' -or $managedCalendarKit.height -ne 720) {
            throw 'New-UDManagedCalendarKit changed its default settings.'
        }
        foreach ($commandName in @('New-UDCalendarKit', 'New-UDManagedCalendarKit')) {
            $preset = & $commandName -Theme 'CALM'
            if ($preset.theme -cne 'calm') {
                throw "$commandName did not apply an explicit CalendarKit preset."
            }
        }
        foreach ($commandName in @('New-UDCalendarKit', 'New-UDManagedCalendarKit')) {
            $custom = & $commandName -DefaultView 'MONTH' -Theme 'VIVID' -Layout 'FOCUS' -Language 'FR'
            if ($custom.defaultView -cne 'month' -or $custom.theme -cne 'vivid' -or
                $custom.layout -cne 'focus' -or $custom.language -cne 'fr') {
                throw "$commandName did not normalize case-insensitive options."
            }
        }
        & $module {
            function script:Set-UDElement {
                param($Id, $Properties)
                $script:CalendarTestUpdate = $Properties
            }
        }
        Set-UDCalendarEvent -Id 'test-calendar' -Events @()
        $update = & $module { $script:CalendarTestUpdate }
        if ($null -eq $update.setEvents -or
            $update.setEvents -isnot [array] -or
            $update.setEvents.Count -ne 0) {
            throw 'An empty event list must be sent as an empty array.'
        }
        Set-UDCalendarEvent -Id 'test-calendar' -Events @([pscustomobject]@{
            id = '1'
            title = 'Test'
            start = [datetime]'2026-01-01T10:00:00'
        })
        $update = & $module { $script:CalendarTestUpdate }
        if ($update.setEvents.Count -ne 1 -or $update.setEvents[0].id -ne '1' -or
            $update.setEvents[0].start -notmatch '^2026-01-01T10:00:00') {
            throw 'An object event must be sent with an ISO timestamp.'
        }
        Add-UDCalendarEvent -Id 'test-calendar' -EventData ([pscustomobject]@{
            title = 'Added event'
            start = [datetime]'2026-01-01T10:00:00'
        })
        $update = & $module { $script:CalendarTestUpdate }
        if (-not $update.addEvent.id -or $update.addEvent.title -ne 'Added event' -or
            $update.addEvent.start -notmatch '^2026-01-01T10:00:00') {
            throw 'An added object event must receive an ID and an ISO timestamp.'
        }
        Write-Host "Import and exports verified: $modulePath"
    } finally {
        Remove-Module $moduleName -Force -ErrorAction SilentlyContinue
    }
}
