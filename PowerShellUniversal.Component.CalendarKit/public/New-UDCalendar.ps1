function New-UDCalendar {
    <#
.SYNOPSIS
Creates a new calendar component using CalendarKit Pro.

.DESCRIPTION
Creates a CalendarKit Pro component with day, week, month, and agenda views. Allows adding, updating, and deleting events.
Changes remain browser-local unless callbacks persist them. Use inside a PSU app.
All-day end dates are exclusive; timed callback dates are ISO 8601 timestamps.

.PARAMETER Id
The ID of the calendar component. Defaults to a new GUID.

.PARAMETER InitialEvents
An array of initial events to display on the calendar. Each event should be a hashtable with the following properties:
- id: Unique identifier for the event
- title: Event title
- start: Start date/time (ISO 8601 format or DateTime)
- end: End date/time (ISO 8601 format or DateTime)

.PARAMETER DefaultView
The default view: month, week, day, or agenda. Defaults to week.

.PARAMETER OnEventAdd
An endpoint (ScriptBlock) that is called when an event is added to the calendar.
Receives the event object in $EventData.

.PARAMETER OnEventUpdate
An endpoint (ScriptBlock) that is called when an event is updated.
Receives the event object in $EventData, including after dragging or resizing.

.PARAMETER OnEventDelete
An endpoint (ScriptBlock) that is called when an event is deleted.
Receives the event object in $EventData.

.PARAMETER WeekStartsOn
The day of the week the calendar starts on. 0 = Sunday, 1 = Monday, etc. Defaults to 0 (Sunday).

.PARAMETER Locale
The calendar locale: en-US or fr. Defaults to en-US.

.PARAMETER ReadOnly
Disables user editing. This is a presentation setting, not an authorization boundary.

.PARAMETER Height
Calendar height in pixels. If omitted, the scheduler uses 720 pixels.

.PARAMETER Theme
Defaults to app: follows the PSU app palette and typography, including live theme
picker changes. Choose calm, vivid, or editorial for a CalendarKit preset instead.
All options follow the PSU light/dark mode.

.EXAMPLE
$Events = @(
    @{
        id = "1"
        title = "Team Meeting"
        start = "2026-01-26T10:00:00"
        end = "2026-01-26T11:00:00"
    }
)

$calendarParameters = @{
    Id = 'calendar1'
    InitialEvents = $Events
    DefaultView = 'week'
}
New-UDCalendar @calendarParameters

.EXAMPLE
$calendarParameters = @{
    Id = 'calendar1'
    DefaultView = 'month'
    OnEventAdd = {
        $toastParameters = @{ Message = "Event added: $($EventData.title)" }
        Show-UDToast @toastParameters
    }
}
New-UDCalendar @calendarParameters

.OUTPUTS
System.Collections.Hashtable
    The ud-calendar component description consumed by PSU.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Id = (New-Guid).ToString(),
        
        [Parameter()]
        [array]$InitialEvents = @(),
        
        [Parameter()]
        [ValidateSet('month', 'week', 'day', 'agenda')]
        [string]$DefaultView = 'week',
        
        [Parameter()]
        [Endpoint]$OnEventAdd,
        
        [Parameter()]
        [Endpoint]$OnEventUpdate,
        
        [Parameter()]
        [Endpoint]$OnEventDelete,
        
        [Parameter()]
        [ValidateRange(0, 6)]
        [int]$WeekStartsOn = 0,
        
        [Parameter()]
        [ValidateSet('en-US', 'fr')]
        [string]$Locale = 'en-US',

        [Parameter()]
        [switch]$ReadOnly,

        [Parameter()]
        [ValidateRange(1, 10000)]
        [int]$Height,

        [Parameter()]
        [ValidateSet('app', 'calm', 'vivid', 'editorial')]
        [string]$Theme = 'app'
    )

    # Register endpoints
    if ($OnEventAdd) {
        $OnEventAdd.Register($Id + "eventAdd", $PSCmdlet)
    }
    
    if ($OnEventUpdate) {
        $OnEventUpdate.Register($Id + "eventUpdate", $PSCmdlet)
    }
    
    if ($OnEventDelete) {
        $OnEventDelete.Register($Id + "eventDelete", $PSCmdlet)
    }

    $component = @{
        assetId       = $Script:AssetId 
        isPlugin      = $true 
        type          = "ud-calendar"
        id            = $Id
        initialEvents = $InitialEvents
        defaultView   = $DefaultView.ToLowerInvariant()
        readOnly      = [bool]$ReadOnly
        onEventAdd    = $OnEventAdd
        onEventUpdate = $OnEventUpdate
        onEventDelete = $OnEventDelete
        weekStartsOn  = $WeekStartsOn
        locale        = $Locale
        theme         = $Theme.ToLowerInvariant()
    }
    if ($PSBoundParameters.ContainsKey('Height')) {
        $component.height = $Height
    }
    $component
}
