function Initialize-UDCalendarSqlite {
    <#
.SYNOPSIS
Creates the CalendarKit SQLite schema when needed.
.DESCRIPTION
Creates the database directory, event and calendar tables, membership index, and
default calendar without replacing existing data. The default initially permits
all authenticated users to view and edit. Requires sqlite3 on PATH.
.PARAMETER Path
SQLite database path. Defaults to Get-UDCalendarDatabasePath.
.EXAMPLE
Initialize-UDCalendarSqlite
# Initializes the configured database.
.OUTPUTS
None.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Path = (Get-UDCalendarDatabasePath)
    )
    $splitParameters = @{ Path = [System.IO.Path]::GetFullPath($Path); Parent = $true }
    $directory = Split-Path @splitParameters
    $testParameters = @{ LiteralPath = $directory; PathType = 'Container' }
    if (-not (Test-Path @testParameters)) {
        $directoryParameters = @{ Path = $directory; ItemType = 'Directory'; Force = $true; ErrorAction = 'Stop' }
        $null = New-Item @directoryParameters
    }
    $query = @'
CREATE TABLE IF NOT EXISTS calendar_events (
  id TEXT PRIMARY KEY,
  title TEXT NOT NULL,
  start TEXT NULL,
  end TEXT NULL,
  allDay INTEGER NOT NULL DEFAULT 0,
  extendedProps TEXT NULL
);
CREATE TABLE IF NOT EXISTS calendars (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  color TEXT NOT NULL,
  access_json TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS calendar_event_membership (
  event_id TEXT PRIMARY KEY,
  calendar_id TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS calendar_event_details (
  event_id TEXT PRIMARY KEY,
  details_json TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS calendar_event_versions (
  event_id TEXT PRIMARY KEY,
  version TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS calendar_event_membership_calendar ON calendar_event_membership(calendar_id);
INSERT OR IGNORE INTO calendar_event_versions(event_id,version)
SELECT id,lower(hex(randomblob(16))) FROM calendar_events;
INSERT OR IGNORE INTO calendars (id, name, color, access_json)
VALUES ('default', 'Default', '#1565c0',
 '{"AllAuthenticatedView":true,"AllAuthenticatedEdit":true,"ViewUsers":[],"ViewRoles":[],"EditUsers":[],"EditRoles":[],"ManageUsers":[],"ManageRoles":[]}');
'@
    $sqliteParameters = @{ Path = $Path; Query = $query }
    $null = Invoke-CalendarSqlite @sqliteParameters
}
