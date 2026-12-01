function Add-UDCalendarEvent {
    <#
.SYNOPSIS
Adds an event to a calendar component.

.DESCRIPTION
Pushes an event to an existing New-UDCalendarKit component using Set-UDElement.
This does not persist the event or invoke its add callback. Requires PSU app context.
DateTime and DateTimeOffset values are converted to round-trip strings.

.PARAMETER Id
The ID of the calendar component to add the event to.

.PARAMETER EventData
A hashtable or custom object representing the event with the following properties:
- id: Unique identifier for the event; generated if omitted
- title: Event title
- start: Start date/time (ISO 8601 format or DateTime)
- end: End date/time (ISO 8601 format or DateTime)

.EXAMPLE
$NewEvent = @{
    id = "2"
    title = "New Meeting"
    start = "2026-01-27T14:00:00"
    end = "2026-01-27T15:00:00"
}
$addParameters = @{ Id = 'calendar1'; EventData = $NewEvent }
Add-UDCalendarEvent @addParameters

.OUTPUTS
None.
#>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Id,
        
        [Parameter(Mandatory)]
        $EventData
    )
    
    $eventParameters = @{ Event = $EventData }
    $EventData = ConvertTo-UDCalendarEventHashtable @eventParameters

    # Convert DateTime/DateTimeOffset to ISO 8601 (round-trip) strings if needed.
    # This avoids culture-specific strings that PowerShell AJAX binding can't round-trip reliably.
    if ($EventData.start -is [DateTime]) {
        $EventData.start = $EventData.start.ToString('o')
    }
    if ($EventData.start -is [DateTimeOffset]) {
        $EventData.start = $EventData.start.ToString('o')
    }
    if ($EventData.end -is [DateTime]) {
        $EventData.end = $EventData.end.ToString('o')
    }
    if ($EventData.end -is [DateTimeOffset]) {
        $EventData.end = $EventData.end.ToString('o')
    }
    
    # Ensure event has an ID
    if (-not $EventData.id) {
        $EventData.id = (New-Guid).ToString()
    }
    
    $elementParameters = @{ Id = $Id; Properties = @{ addEvent = $EventData } }
    Set-UDElement @elementParameters
}
