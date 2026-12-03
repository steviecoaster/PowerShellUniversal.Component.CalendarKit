function New-UDCalendarKit {
    <#
.SYNOPSIS
Creates a CalendarKit Pro calendar component.
.DESCRIPTION
Creates a CalendarKit Pro Scheduler with browser-local event state and its native
event editor. Register callbacks to persist changes; this command does not
use SQLite or the managed calendar API. Requires a PSU host that provides React 18
or 19.
All-day end dates are exclusive; timed callback dates are ISO 8601 timestamps.
.PARAMETER Id
Unique component ID. Defaults to a new GUID.
.PARAMETER InitialEvents
Initial event array with title, start, and optional id, end, allDay, and
extendedProps. The browser generates missing IDs and defaults a missing end to
one day after start for all-day events or one hour after start for timed events.
.PARAMETER DefaultView
Initial CalendarKit view: month, week, day, or agenda. Defaults to week.
.PARAMETER Calendars
Calendar definitions with id, label, color, and optional active. Events use
calendarId to select a calendar. Sidebar visibility changes are browser-local.
.PARAMETER ActiveCalendarId
Default calendar ID for newly created events.
.PARAMETER WeekStartsOn
First day of the week: 0 (Sunday) through 6 (Saturday). Defaults to 0.
.PARAMETER OnEventAdd
Endpoint called when a user creates an event. Receives the event in $EventData.
.PARAMETER OnEventUpdate
Endpoint called when a user edits, moves, or resizes an event. Receives $EventData.
.PARAMETER OnEventDelete
Endpoint called when a user deletes an event. Receives the deleted event in $EventData.
.PARAMETER ReadOnly
Disables editing. This is a presentation setting, not an authorization boundary.
.PARAMETER Height
Calendar height in pixels. Defaults to 720.
.PARAMETER Theme
Defaults to app: follows the PSU app palette and typography, including live theme
picker changes. Choose calm, vivid, or editorial to use a CalendarKit preset instead.
All options follow the PSU light/dark mode.
.PARAMETER Layout
CalendarKit layout: classic, focus, or flow. Defaults to classic.
.PARAMETER Language
CalendarKit interface language: en or fr. Defaults to en.
.EXAMPLE
$calendarParameters = @{
    Id = 'calendar-kit-demo'
    InitialEvents = @(@{
        id = 'planning'
        title = 'Planning'
        start = '2026-12-10T10:00:00'
        end = '2026-12-10T11:00:00'
    })
    OnEventAdd = { Show-UDToast -Message "Added $($EventData.title)" }
}
New-UDCalendarKit @calendarParameters
# Creates a CalendarKit Pro calendar.
.OUTPUTS
System.Collections.Hashtable
    The ud-calendar-kit component description consumed by PSU.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Id = (New-Guid).ToString(),

        [Parameter()]
        [array]$InitialEvents = @(),

        [Parameter()]
        [array]$Calendars,

        [Parameter()]
        [string]$ActiveCalendarId,

        [Parameter()]
        [ValidateSet('month', 'week', 'day', 'agenda')]
        [string]$DefaultView = 'week',

        [Parameter()]
        [ValidateRange(0, 6)]
        [int]$WeekStartsOn = 0,

        [Parameter()]
        [Endpoint]$OnEventAdd,

        [Parameter()]
        [Endpoint]$OnEventUpdate,

        [Parameter()]
        [Endpoint]$OnEventDelete,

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

    foreach ($endpoint in @(
        @{ Value = $OnEventAdd; Suffix = 'calendarKitEventAdd' },
        @{ Value = $OnEventUpdate; Suffix = 'calendarKitEventUpdate' },
        @{ Value = $OnEventDelete; Suffix = 'calendarKitEventDelete' }
    )) {
        if ($endpoint.Value) {
            $endpoint.Value.Register($Id + $endpoint.Suffix, $PSCmdlet)
        }
    }

    @{
        assetId = $Script:AssetId
        isPlugin = $true
        type = 'ud-calendar-kit'
        id = $Id
        initialEvents = $InitialEvents
        calendars = $Calendars
        activeCalendarId = $ActiveCalendarId
        defaultView = $DefaultView.ToLowerInvariant()
        weekStartsOn = $WeekStartsOn
        readOnly = [bool]$ReadOnly
        height = $Height
        theme = $Theme.ToLowerInvariant()
        layout = $Layout.ToLowerInvariant()
        language = $Language.ToLowerInvariant()
        onEventAdd = $OnEventAdd
        onEventUpdate = $OnEventUpdate
        onEventDelete = $OnEventDelete
    }
}
