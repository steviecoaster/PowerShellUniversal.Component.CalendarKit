function Invoke-CalendarSqlite {
    <#
.SYNOPSIS
Executes SQL with the sqlite3 command-line client.
.DESCRIPTION
Finds sqlite3 on PATH, enables batch mode and JSON output, and applies a five-second
busy timeout. Throws on a nonzero exit code and deserializes nonempty JSON output.
Only trusted internal SQL should be passed to this helper.
.PARAMETER Path
Path of the SQLite database to open.
.PARAMETER Query
SQL statements to execute.
.EXAMPLE
$sqliteParameters = @{
    Path = 'C:\CalendarKit\CalendarKit.db'
    Query = 'SELECT id FROM calendars;'
}
Invoke-CalendarSqlite @sqliteParameters
# Returns calendar IDs from the database.
.OUTPUTS
System.Object
    Deserialized result rows, or no output for statements without results.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Path,

        [Parameter()]
        [string]$Query
    )
    $commandParameters = @{ Name = 'sqlite3'; CommandType = 'Application'; ErrorAction = 'Stop' }
    $selectParameters = @{ First = 1 }
    $sqlite = Get-Command @commandParameters | Select-Object @selectParameters
    $sqliteArguments = @('-batch', '-bail', '-json', $Path)
    $output = @(".timeout 5000`n$Query" | & $sqlite.Source @sqliteArguments 2>&1)
    if ($LASTEXITCODE -ne 0) {
        throw "SQLite query failed: $($output -join "`n")"
    }
    if ($output.Count -gt 0) {
        $json = $output -join "`n"
        $jsonParameters = @{ Json = $json }
        return @(ConvertFrom-CalendarJson @jsonParameters)
    }
}
