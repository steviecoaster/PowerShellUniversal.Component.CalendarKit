function Remove-UDCalendarEvent {
    <#
.SYNOPSIS
Deletes a persisted calendar event.
.DESCRIPTION
Deletes the event and its membership in the specified calendar. Throws when no
matching event exists. Does not push updates to open browser components.
This trusted operation does not authorize users; use Invoke-UDCalendarApi for
requests made on behalf of users.
.PARAMETER Path
SQLite database path. Defaults to Get-UDCalendarDatabasePath.
.PARAMETER Id
ID of the event to delete.
.PARAMETER CalendarId
Calendar containing the event. Defaults to default.
.PARAMETER ExpectedAccessJson
Internal concurrency guard containing the previously read calendar _accessJson.
An access mismatch throws UnauthorizedAccessException; it is not authorization.
.EXAMPLE
$removeParameters = @{ Id = 'meeting-1'; CalendarId = 'default' }
Remove-UDCalendarEvent @removeParameters
# Deletes the stored event from the default calendar.
.OUTPUTS
None.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Path = (Get-UDCalendarDatabasePath),

        [Parameter(Mandatory)]
        [string]$Id,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$CalendarId = 'default',

        [Parameter()]
        [string]$ExpectedAccessJson
    )
    $initializeParameters = @{ Path = $Path }
    Initialize-UDCalendarSqlite @initializeParameters
    $literalParameters = @{ Value = $Id }
    $idSql = ConvertTo-CalendarSqlLiteral @literalParameters
    $literalParameters.Value = $CalendarId
    $calendarSql = ConvertTo-CalendarSqlLiteral @literalParameters
    $guard = if ($PSBoundParameters.ContainsKey('ExpectedAccessJson')) {
        $literalParameters.Value = $ExpectedAccessJson
        "EXISTS(SELECT 1 FROM calendars WHERE id=$calendarSql AND access_json=$(ConvertTo-CalendarSqlLiteral @literalParameters))"
    } else {
        '1'
    }
    $query = "BEGIN IMMEDIATE; CREATE TEMP TABLE result(changed INTEGER,allowed INTEGER); DELETE FROM calendar_events WHERE id=$idSql AND COALESCE((SELECT calendar_id FROM calendar_event_membership WHERE event_id=calendar_events.id),'default')=$calendarSql AND $guard; INSERT INTO result VALUES(changes(),$guard); DELETE FROM calendar_event_membership WHERE event_id=$idSql AND (SELECT changed FROM result)=1; DELETE FROM calendar_event_details WHERE event_id=$idSql AND (SELECT changed FROM result)=1; DELETE FROM calendar_event_versions WHERE event_id=$idSql AND (SELECT changed FROM result)=1; SELECT changed,allowed FROM result; COMMIT;"
    $sqliteParameters = @{ Path = $Path; Query = $query }
    $result = @(Invoke-CalendarSqlite @sqliteParameters)
    if ($result.Count -eq 1 -and $result[0].allowed -ne 1) {
        throw [System.UnauthorizedAccessException]::new('Calendar access changed. Retry the request.')
    }
    if ($result.Count -ne 1 -or $result[0].changed -ne 1) {
        throw [System.Collections.Generic.KeyNotFoundException]::new("Event '$Id' not found.")
    }
}
