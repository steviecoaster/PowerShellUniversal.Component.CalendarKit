function Get-UDCalendarDatabasePath {
    <#
.SYNOPSIS
Resolves the CalendarKit SQLite database path.
.DESCRIPTION
Returns UDCALENDAR_DATABASE_PATH when set. Otherwise uses CalendarKit\CalendarKit.db
under ProgramData on Windows. Does not create files. Module import secures the
default path's dedicated directory. Per-command Path overrides need separate ACLs.
Throws when ProgramData is missing.
.EXAMPLE
Get-UDCalendarDatabasePath
# Returns the database path used by the data and API functions.
.OUTPUTS
System.String
    The configured or default database path.
#>
    [CmdletBinding()]
    param()

    if ($env:UDCALENDAR_DATABASE_PATH) {
        return $env:UDCALENDAR_DATABASE_PATH
    }
    if ($env:OS -eq 'Windows_NT') {
        if (-not $env:ProgramData) {
            throw 'ProgramData is not set.'
        }
        $root = $env:ProgramData
    } else {
        if (-not $env:HOME) {
            throw 'HOME is not set.'
        }
        $root = $env:HOME
    }
    $directoryParameters = @{ Path = $root; ChildPath = 'CalendarKit' }
    $pathParameters = @{ Path = (Join-Path @directoryParameters); ChildPath = 'CalendarKit.db' }
    return (Join-Path @pathParameters)
}
