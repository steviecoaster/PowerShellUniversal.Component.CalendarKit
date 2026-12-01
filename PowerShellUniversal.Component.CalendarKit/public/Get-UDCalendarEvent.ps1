function Get-UDCalendarEvent {
    <#
.SYNOPSIS
Reads persisted events from a calendar.
.DESCRIPTION
Initializes the database if needed and returns events ordered by start and ID.
This trusted server-side operation does not authorize users; use Invoke-UDCalendarApi
for user requests. All-day end dates are exclusive.
.PARAMETER Path
SQLite database path. Defaults to Get-UDCalendarDatabasePath.
.PARAMETER Id
Optional event ID filter. No matching event produces no output.
.PARAMETER CalendarId
Calendar to read. Defaults to default.
.PARAMETER ExpectedAccessJson
Internal concurrency guard containing the exact previously read _accessJson value.
Throws UnauthorizedAccessException if the calendar access JSON no longer matches.
This guard does not replace authorization.
.EXAMPLE
$eventParameters = @{ CalendarId = 'default' }
Get-UDCalendarEvent @eventParameters
# Lists events in the default calendar.
.OUTPUTS
System.Management.Automation.PSCustomObject
    Event objects with core fields, extendedProps, stored CalendarKit details,
    and an opaque version for conditional event updates.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Path = (Get-UDCalendarDatabasePath),

        [Parameter()]
        [string]$Id,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$CalendarId = 'default',

        [Parameter()]
        [string]$ExpectedAccessJson
    )
    $initializeParameters = @{ Path = $Path }
    Initialize-UDCalendarSqlite @initializeParameters
    $literalParameters = @{ Value = $CalendarId }
    $calendarSql = ConvertTo-CalendarSqlLiteral @literalParameters
    $where = if ($PSBoundParameters.ContainsKey('Id')) {
        $literalParameters.Value = $Id
        " AND e.id = $(ConvertTo-CalendarSqlLiteral @literalParameters)"
    } else {
        ''
    }
    $guard = if ($PSBoundParameters.ContainsKey('ExpectedAccessJson')) {
        $literalParameters.Value = $ExpectedAccessJson
        "EXISTS(SELECT 1 FROM calendars WHERE id=$calendarSql AND access_json=$(ConvertTo-CalendarSqlLiteral @literalParameters))"
    } else {
        '1'
    }
    $query = "SELECT 0 AS sentinel,e.id,e.title,e.start,e.end,e.allDay,e.extendedProps,d.details_json,v.version FROM calendar_events e LEFT JOIN calendar_event_membership m ON m.event_id=e.id LEFT JOIN calendar_event_details d ON d.event_id=e.id JOIN calendar_event_versions v ON v.event_id=e.id WHERE COALESCE(m.calendar_id,'default')=$calendarSql AND $guard$where UNION ALL SELECT 1,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL WHERE NOT ($guard) ORDER BY start,id;"
    $sqliteParameters = @{ Path = $Path; Query = $query }
    $rows = @(Invoke-CalendarSqlite @sqliteParameters)
    foreach ($row in $rows) {
        if ($row.sentinel -eq 1) {
            throw [System.UnauthorizedAccessException]::new('Calendar access changed. Retry the request.')
        }
        $extended = if ($row.extendedProps) {
            $jsonParameters = @{ InputObject = $row.extendedProps; ErrorAction = 'Stop' }
            ConvertFrom-Json @jsonParameters
        } else {
            @{}
        }
        $event = [ordered]@{
            id = $row.id
            title = $row.title
            start = $row.start
            end = $row.end
            allDay = [bool]$row.allDay
            extendedProps = $extended
            version = $row.version
        }
        if ($row.details_json) {
            $jsonParameters = @{ Json = $row.details_json }
            $details = ConvertFrom-CalendarJson @jsonParameters
            foreach ($property in $details.PSObject.Properties) {
                $event[$property.Name] = $property.Value
            }
        }
        [pscustomobject]$event
    }
}
