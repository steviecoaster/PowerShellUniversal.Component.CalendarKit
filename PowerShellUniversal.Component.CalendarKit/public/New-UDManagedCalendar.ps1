function New-UDManagedCalendar {
    <#
.SYNOPSIS
Creates an API-backed calendar component.
.DESCRIPTION
Displays accessible calendars and persists changes through the authenticated
CalendarKit API. Provides calendar visibility, event editing, and management
controls according to effective permissions. PSU automatically loads the installed
module's .universal endpoint definitions. Use inside an authenticated PSU app.
.PARAMETER Id
Unique component ID. Defaults to a new GUID.
.PARAMETER DefaultView
Initial view: month, week, day, or agenda. Defaults to week.
.PARAMETER WeekStartsOn
First day of the week, from 0 (Sunday) to 6 (Saturday). Defaults to 0.
.PARAMETER Locale
Calendar locale: en-US or fr. Defaults to en-US.
.PARAMETER ApiBase
Base URL of the CalendarKit API. Defaults to /calendarkit.
.PARAMETER ReadOnly
Disables editing and hides selection and management controls. Displays all
accessible calendars. This presentation setting is not an authorization boundary.
.PARAMETER Height
Calendar height in pixels, from 1 to 10000. Omit for 720 pixels.
.PARAMETER Theme
Defaults to app: follows the PSU app palette and typography, including live theme
picker changes. Choose calm, vivid, or editorial for a CalendarKit preset instead.
All options follow the PSU light/dark mode.
.EXAMPLE
$calendarParameters = @{ Id = 'team-calendar'; DefaultView = 'month' }
New-UDManagedCalendar @calendarParameters
Displays an editable calendar using the caller's API permissions.
.EXAMPLE
$calendarParameters = @{
    Id = 'schedule'
    ReadOnly = $true
    Height = 400
}
New-UDManagedCalendar @calendarParameters
Displays accessible calendars without editing or management controls.
.OUTPUTS
System.Collections.Hashtable
    The ud-managed-calendar component description consumed by PSU.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Id = (New-Guid).ToString(),

        [Parameter()]
        [ValidateSet('month', 'week', 'day', 'agenda')]
        [string]$DefaultView = 'week',

        [Parameter()]
        [ValidateRange(0, 6)]
        [int]$WeekStartsOn = 0,

        [Parameter()]
        [ValidateSet('en-US', 'fr')]
        [string]$Locale = 'en-US',

        [Parameter()]
        [string]$ApiBase = '/calendarkit',

        [Parameter()]
        [switch]$ReadOnly,

        [Parameter()]
        [ValidateRange(1, 10000)]
        [int]$Height,

        [Parameter()]
        [ValidateSet('app', 'calm', 'vivid', 'editorial')]
        [string]$Theme = 'app'
    )
    $component = @{
        assetId = $Script:AssetId
        isPlugin = $true
        type = 'ud-managed-calendar'
        id = $Id
        defaultView = $DefaultView.ToLowerInvariant()
        readOnly = [bool]$ReadOnly
        weekStartsOn = $WeekStartsOn
        locale = $Locale
        apiBase = $ApiBase.TrimEnd('/')
        theme = $Theme.ToLowerInvariant()
    }
    if ($PSBoundParameters.ContainsKey('Height')) {
        $component.height = $Height
    }
    $component
}
