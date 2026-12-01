function Set-UDCalendarEvent {
    <#
.SYNOPSIS
Replaces all events on a calendar component.

.DESCRIPTION
Pushes an entire event array to the client and replaces the calendar's event state.
Useful when events are managed server-side (e.g. in $Session) and you want a reliable refresh.
Targets New-UDCalendarKit and requires PSU app context. Does not persist changes or
invoke event callbacks. An empty array clears the calendar; null entries are skipped.

.PARAMETER Id
The ID of the calendar component.

.PARAMETER Events
Array of events. Each event can be a hashtable or object with properties:
id, title, start, end, allDay, extendedProps.
start/end may be strings (ISO 8601) or DateTime/DateTimeOffset.

.EXAMPLE
$refreshParameters = @{ Id = 'calendar1'; Events = @(Get-UDCalendarEvent) }
Set-UDCalendarEvent @refreshParameters
# Replaces the displayed events with the default calendar's stored events.

.EXAMPLE
$clearParameters = @{ Id = 'calendar1'; Events = @() }
Set-UDCalendarEvent @clearParameters
# Clears the displayed events without deleting persisted data.

.OUTPUTS
None.
#>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Id,

        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [array]$Events
    )

    $normalized = @(foreach ($evt in $Events) {
        if ($null -eq $evt) {
            continue
        }
        $eventParameters = @{ Event = $evt }
        $h = ConvertTo-UDCalendarEventHashtable @eventParameters

        if ($h.start -is [DateTime]) {
            $h.start = $h.start.ToString('o')
        }
        if ($h.start -is [DateTimeOffset]) {
            $h.start = $h.start.ToString('o')
        }
        if ($h.end -is [DateTime]) {
            $h.end = $h.end.ToString('o')
        }
        if ($h.end -is [DateTimeOffset]) {
            $h.end = $h.end.ToString('o')
        }

        $h
    })

    $elementParameters = @{ Id = $Id; Properties = @{ setEvents = $normalized } }
    Set-UDElement @elementParameters
}
