function Get-UDCalendar {
    <#
.SYNOPSIS
Reads stored calendar metadata and grants.
.DESCRIPTION
Initializes the database if needed and returns calendars ordered by name and ID.
This trusted server-side operation returns grants without user authorization.
Use Invoke-UDCalendarManagementApi for permission-filtered user requests.
.PARAMETER Path
SQLite database path. Defaults to Get-UDCalendarDatabasePath.
.PARAMETER Id
Optional calendar ID filter. No matching calendar produces no output.
.EXAMPLE
$calendarParameters = @{ Id = 'default' }
Get-UDCalendar @calendarParameters
# Reads the default calendar and its grants.
.OUTPUTS
System.Management.Automation.PSCustomObject
    Calendar metadata, grant fields, and internal _accessJson concurrency value.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Path = (Get-UDCalendarDatabasePath),

        [Parameter()]
        [string]$Id
    )
    $initializeParameters = @{ Path = $Path }
    Initialize-UDCalendarSqlite @initializeParameters
    $where = if ($PSBoundParameters.ContainsKey('Id')) {
        $literalParameters = @{ Value = $Id }
        " WHERE id=$(ConvertTo-CalendarSqlLiteral @literalParameters)"
    } else {
        ''
    }
    $sqliteParameters = @{ Path = $Path; Query = "SELECT id,name,color,access_json FROM calendars$where ORDER BY name,id;" }
    foreach ($row in @(Invoke-CalendarSqlite @sqliteParameters)) {
        $jsonParameters = @{ Json = $row.access_json }
        $access = ConvertFrom-CalendarJson @jsonParameters
        [pscustomobject]@{
            id = $row.id
            name = $row.name
            color = $row.color
            _accessJson = $row.access_json
            AllAuthenticatedView = [bool]$access.AllAuthenticatedView
            AllAuthenticatedEdit = [bool]$access.AllAuthenticatedEdit
            ViewUsers = @($access.ViewUsers)
            ViewRoles = @($access.ViewRoles)
            EditUsers = @($access.EditUsers)
            EditRoles = @($access.EditRoles)
            ManageUsers = @($access.ManageUsers)
            ManageRoles = @($access.ManageRoles)
        }
    }
}
