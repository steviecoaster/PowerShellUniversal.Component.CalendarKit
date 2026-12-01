function Remove-UDCalendar {
    <#
.SYNOPSIS
Deletes an empty non-default calendar.
.DESCRIPTION
Removes persisted calendar metadata. Throws for the default calendar, a calendar
containing events, or a missing calendar. This trusted server-side operation does
not authorize users; use Invoke-UDCalendarManagementApi for user requests.
.PARAMETER Path
SQLite database path. Defaults to Get-UDCalendarDatabasePath.
.PARAMETER Id
ID of the empty calendar to delete.
.PARAMETER ExpectedAccessJson
Internal concurrency guard containing the previously read _accessJson.
An access mismatch throws UnauthorizedAccessException; it is not authorization.
.EXAMPLE
$removeParameters = @{ Id = 'retired-team' }
Remove-UDCalendar @removeParameters
# Deletes the specified calendar if it exists and is empty.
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
        [string]$ExpectedAccessJson
    )
    if ($Id -eq 'default') {
        throw [System.ArgumentException]::new('The default calendar cannot be deleted.')
    }
    $initializeParameters = @{ Path = $Path }
    Initialize-UDCalendarSqlite @initializeParameters
    $literalParameters = @{ Value = $Id }
    $idSql = ConvertTo-CalendarSqlLiteral @literalParameters
    $guard = if ($PSBoundParameters.ContainsKey('ExpectedAccessJson')) {
        $literalParameters.Value = $ExpectedAccessJson
        "EXISTS(SELECT 1 FROM calendars WHERE id=$idSql AND access_json=$(ConvertTo-CalendarSqlLiteral @literalParameters))"
    } else {
        '1'
    }
    $query = "BEGIN IMMEDIATE; CREATE TEMP TABLE access_guard(allowed INTEGER); INSERT INTO access_guard VALUES($guard); DELETE FROM calendars WHERE id=$idSql AND (SELECT allowed FROM access_guard)=1 AND NOT EXISTS(SELECT 1 FROM calendar_event_membership WHERE calendar_id=$idSql); SELECT changes() AS changed,(SELECT allowed FROM access_guard) AS allowed; COMMIT;"
    $sqliteParameters = @{ Path = $Path; Query = $query }
    $result = @(Invoke-CalendarSqlite @sqliteParameters)
    if ($result.Count -eq 1 -and $result[0].allowed -ne 1) {
        throw [System.UnauthorizedAccessException]::new('Calendar access changed. Retry the request.')
    }
    if ($result.Count -ne 1 -or $result[0].changed -ne 1) {
        $calendarParameters = @{ Path = $Path; Id = $Id }
        if (@(Get-UDCalendar @calendarParameters).Count) {
            throw [System.InvalidOperationException]::new('Delete the calendar events before deleting the calendar.')
        }
        throw [System.Collections.Generic.KeyNotFoundException]::new('Calendar not found.')
    }
}
