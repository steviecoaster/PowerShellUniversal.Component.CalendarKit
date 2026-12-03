function New-UDManagedCalendarKit {
    <#
.SYNOPSIS
Creates an API-backed CalendarKit Pro calendar.
.DESCRIPTION
Loads calendars and events from the authenticated CalendarKit API and persists
event changes through that API. Includes calendar management and permission controls.
Cross-calendar event moves are not supported. Requires a PSU host that provides
React 18 or 19. Browser requests use the signed-in user's same-origin credentials;
the included authenticated API endpoints and sqlite3 must be available. Changes
from other clients are not automatically pushed to open calendars.
.PARAMETER Id
Unique component ID. Defaults to a new GUID.
.PARAMETER DefaultView
Initial CalendarKit view: month, week, day, or agenda. Defaults to week.
.PARAMETER WeekStartsOn
First day of the week: 0 (Sunday) through 6 (Saturday). Defaults to 0.
.PARAMETER ApiBase
Base URL of the CalendarKit API. Defaults to /calendarkit.
.PARAMETER ReadOnlyEvents
Additional app-supplied events displayed alongside API events. These events
cannot be edited or deleted and are never saved through the calendar API.
.PARAMETER ReadOnly
Disables editing. This is a presentation setting; API permissions remain authoritative.
.PARAMETER Height
Calendar height in pixels. Defaults to 720.
.PARAMETER Theme
Defaults to app: follows the PSU app palette and typography, including live theme
picker changes. Choose calm, vivid, or editorial to use a CalendarKit preset instead.
All options follow the PSU light/dark mode.
.PARAMETER Layout
CalendarKit layout: classic, focus, or flow. Defaults to classic.
.PARAMETER Language
CalendarKit interface language: en or fr. Defaults to en. Managed settings remain
in English.
.EXAMPLE
$calendarParameters = @{
    Id = 'managed-calendar-kit'
    DefaultView = 'month'
    Theme = 'vivid'
}
New-UDManagedCalendarKit @calendarParameters
# Displays API-accessible calendars and persists event changes.
.OUTPUTS
System.Collections.Hashtable
    The ud-managed-calendar-kit component description consumed by PSU.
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
        [string]$ApiBase = '/calendarkit',

        [Parameter()]
        [array]$ReadOnlyEvents = @(),

        [Parameter()]
        [switch]$ReadOnly,

        [Parameter()]
        [ValidateRange(1, 10000)]
        [int]$Height = 720,

        [Parameter()]
        [ValidateSet('app', 'calm', 'vivid', 'editorial')]
        [string]$Theme = 'app',

        [Parameter()]
        [ValidateSet('classic', 'focus', 'flow')]
        [string]$Layout = 'classic',

        [Parameter()]
        [ValidateSet('en', 'fr')]
        [string]$Language = 'en'
    )

    @{
        assetId = $Script:AssetId
        isPlugin = $true
        type = 'ud-managed-calendar-kit'
        id = $Id
        defaultView = $DefaultView.ToLowerInvariant()
        weekStartsOn = $WeekStartsOn
        apiBase = $ApiBase.TrimEnd('/')
        readOnlyEvents = $ReadOnlyEvents
        readOnly = [bool]$ReadOnly
        height = $Height
        theme = $Theme.ToLowerInvariant()
        layout = $Layout.ToLowerInvariant()
        language = $Language.ToLowerInvariant()
    }
}
