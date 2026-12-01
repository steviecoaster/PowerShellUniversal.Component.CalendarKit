function Save-UDCalendarEvent {
    <#
.SYNOPSIS
Creates or replaces a persisted calendar event.
.DESCRIPTION
Validates and stores an event in an existing calendar, initializing the schema if
needed. Event IDs are globally unique across calendars; this function does not move
events between calendars. Does not push browser updates or authorize users.
Use Invoke-UDCalendarApi for user requests. All-day end dates are exclusive.
.PARAMETER Path
SQLite database path. Defaults to Get-UDCalendarDatabasePath.
.PARAMETER EventData
Hashtable or custom object with required title and start, optional id, end,
boolean allDay, and extendedProps. Use ISO dates or timestamps; end, when supplied,
must follow start. An omitted ID is generated, so provide the existing ID for an
update. Updates replace event fields, so supply the full event object. Supported
CalendarKit details include description, location, recurrence, guests, reminders,
and attachments; other top-level fields are not stored. Guests and reminders are
data only: this command does not send invitations or notifications.
.PARAMETER Mode
Upsert (default) creates or replaces. Create rejects an existing ID.
Update requires an existing event in the specified calendar.
.PARAMETER CalendarId
Destination calendar ID. Defaults to default; the calendar must exist.
.PARAMETER ExpectedAccessJson
Internal concurrency guard containing the previously read calendar _accessJson.
An access mismatch throws UnauthorizedAccessException; it is not authorization.
.PARAMETER ExpectedVersion
Internal event concurrency guard. When supplied with Update, the write succeeds
only if the stored version still matches; otherwise it raises a conflict.
.EXAMPLE
$eventParameters = @{
    Mode = 'Create'
    EventData = @{
        title = 'User group'
        start = '2026-12-01T18:00:00'
        end = '2026-12-01T19:00:00'
        allDay = $false
    }
}
Save-UDCalendarEvent @eventParameters
# Creates a timed event with a generated ID in the default calendar.
.OUTPUTS
System.Management.Automation.PSCustomObject
    The saved event read back from SQLite.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Path = (Get-UDCalendarDatabasePath),

        [Parameter(Mandatory)]
        $EventData,

        [Parameter()]
        [ValidateSet('Upsert', 'Create', 'Update')]
        [string]$Mode = 'Upsert',

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$CalendarId = 'default',

        [Parameter()]
        [string]$ExpectedAccessJson,

        [Parameter()]
        [ValidateNotNullOrEmpty()]
        [string]$ExpectedVersion
    )
    if ($PSBoundParameters.ContainsKey('ExpectedVersion') -and $Mode -ne 'Update') {
        throw [System.ArgumentException]::new('ExpectedVersion requires Update mode.')
    }
    if ($EventData -is [string] -or $EventData -is [array] -or $EventData -isnot [System.Collections.IDictionary] -and $EventData -isnot [pscustomobject]) {
        throw [System.ArgumentException]::new('EventData must be an object.')
    }
    $serializeParameters = @{ InputObject = $EventData; Depth = 20; Compress = $true; ErrorAction = 'Stop' }
    $json = ConvertTo-Json @serializeParameters
    $jsonParameters = @{ Json = $json }
    $event = ConvertFrom-CalendarJson @jsonParameters
    if (-not $event.id) {
        $memberParameters = @{ NotePropertyName = 'id'; NotePropertyValue = [guid]::NewGuid().ToString(); Force = $true }
        $event | Add-Member @memberParameters
    }
    if ([string]::IsNullOrWhiteSpace([string]$event.title)) {
        throw [System.ArgumentException]::new('Event title is required.')
    }
    if (-not $event.start) {
        throw [System.ArgumentException]::new('Event start is required.')
    }
    $start = [datetimeoffset]::MinValue
    if (-not [datetimeoffset]::TryParse([string]$event.start, [ref]$start)) {
        throw [System.ArgumentException]::new('Event start must be a valid ISO date or timestamp.')
    }
    if ($event.end) {
        $end = [datetimeoffset]::MinValue
        if (-not [datetimeoffset]::TryParse([string]$event.end, [ref]$end) -or $end -le $start) {
            throw [System.ArgumentException]::new('Event end must be a valid date later than start.')
        }
    }
    if ($null -ne $event.allDay -and $event.allDay -isnot [bool]) {
        throw [System.ArgumentException]::new('allDay must be a boolean.')
    }
    $extendedJson = if ($null -ne $event.extendedProps) {
        $serializeParameters.InputObject = $event.extendedProps
        ConvertTo-Json @serializeParameters
    } else {
        '{}'
    }
    $details = [ordered]@{}
    foreach ($field in @('description', 'location', 'color', 'resourceId', 'type', 'icon',
            'draggable', 'resizable', 'attachments', 'guests', 'reminders', 'place', 'recurrence')) {
        $property = $event.PSObject.Properties[$field]
        if ($property -and $null -ne $property.Value) {
            $details[$field] = $property.Value
        }
    }
    $serializeParameters.InputObject = $details
    $detailsJson = ConvertTo-Json @serializeParameters
    $literalParameters = @{ Value = $event.id }
    $id = ConvertTo-CalendarSqlLiteral @literalParameters
    $literalParameters.Value = $event.title
    $title = ConvertTo-CalendarSqlLiteral @literalParameters
    $dateParameters = @{ Value = $event.start }
    $literalParameters.Value = ConvertTo-CalendarDateText @dateParameters
    $startSql = ConvertTo-CalendarSqlLiteral @literalParameters
    $dateParameters.Value = $event.end
    $literalParameters.Value = ConvertTo-CalendarDateText @dateParameters
    $endSql = ConvertTo-CalendarSqlLiteral @literalParameters
    $literalParameters.Value = $extendedJson
    $props = ConvertTo-CalendarSqlLiteral @literalParameters
    $literalParameters.Value = $detailsJson
    $detailsSql = ConvertTo-CalendarSqlLiteral @literalParameters
    $allDay = if ($event.allDay) {
        1
    } else {
        0
    }
    $initializeParameters = @{ Path = $Path }
    Initialize-UDCalendarSqlite @initializeParameters
    $literalParameters.Value = $CalendarId
    $calendarSql = ConvertTo-CalendarSqlLiteral @literalParameters
    $guard = if ($PSBoundParameters.ContainsKey('ExpectedAccessJson')) {
        $literalParameters.Value = $ExpectedAccessJson
        " AND access_json=$(ConvertTo-CalendarSqlLiteral @literalParameters)"
    } else {
        ''
    }
    $allowed = "EXISTS(SELECT 1 FROM calendars WHERE id=$calendarSql$guard)"
    $versionGuard = if ($PSBoundParameters.ContainsKey('ExpectedVersion')) {
        $literalParameters.Value = $ExpectedVersion
        " AND EXISTS(SELECT 1 FROM calendar_event_versions WHERE event_id=$id AND version=$(ConvertTo-CalendarSqlLiteral @literalParameters))"
    } else {
        ''
    }
    $literalParameters.Value = [guid]::NewGuid().ToString('N')
    $newVersion = ConvertTo-CalendarSqlLiteral @literalParameters
    $insert = "INSERT INTO calendar_events (id,title,start,end,allDay,extendedProps) SELECT $id,$title,$startSql,$endSql,$allDay,$props WHERE $allowed"
    $update = "title=$title,start=$startSql,end=$endSql,allDay=$allDay,extendedProps=$props"
    $scope = "COALESCE((SELECT calendar_id FROM calendar_event_membership WHERE event_id=calendar_events.id),'default')=$calendarSql"
    $query = switch ($Mode) {
        'Create' { "$insert ON CONFLICT(id) DO NOTHING" }
        'Update' { "UPDATE calendar_events SET $update WHERE id=$id AND $scope AND $allowed$versionGuard" }
        'Upsert' { "$insert ON CONFLICT(id) DO UPDATE SET $update WHERE $scope" }
    }
    $query = "BEGIN IMMEDIATE; CREATE TEMP TABLE result(changed INTEGER,allowed INTEGER,existing INTEGER); $query; INSERT INTO result VALUES(changes(),$allowed,EXISTS(SELECT 1 FROM calendar_events WHERE id=$id AND $scope)); INSERT OR IGNORE INTO calendar_event_membership(event_id,calendar_id) SELECT $id,$calendarSql WHERE (SELECT changed FROM result)=1; INSERT INTO calendar_event_details(event_id,details_json) SELECT $id,$detailsSql WHERE (SELECT changed FROM result)=1 ON CONFLICT(event_id) DO UPDATE SET details_json=excluded.details_json; INSERT INTO calendar_event_versions(event_id,version) SELECT $id,$newVersion WHERE (SELECT changed FROM result)=1 ON CONFLICT(event_id) DO UPDATE SET version=excluded.version; SELECT changed,allowed,existing FROM result; COMMIT;"
    $sqliteParameters = @{ Path = $Path; Query = $query }
    $result = @(Invoke-CalendarSqlite @sqliteParameters)
    if ($result.Count -eq 1 -and $result[0].allowed -ne 1) {
        if ($PSBoundParameters.ContainsKey('ExpectedAccessJson')) {
            throw [System.UnauthorizedAccessException]::new('Calendar access changed. Retry the request.')
        }
        throw [System.Collections.Generic.KeyNotFoundException]::new('Calendar not found.')
    }
    if ($result.Count -ne 1 -or $result[0].changed -ne 1) {
        if ($Mode -eq 'Create') {
            throw [System.InvalidOperationException]::new("Event '$($event.id)' already exists.")
        }
        if ($PSBoundParameters.ContainsKey('ExpectedVersion') -and $result.Count -eq 1 -and $result[0].existing -eq 1) {
            throw [System.InvalidOperationException]::new('Event changed. Reload and retry.')
        }
        throw [System.Collections.Generic.KeyNotFoundException]::new("Event '$($event.id)' not found.")
    }
    $readParameters = @{ Path = $Path; CalendarId = $CalendarId; Id = $event.id }
    if ($PSBoundParameters.ContainsKey('ExpectedAccessJson')) {
        $readParameters.ExpectedAccessJson = $ExpectedAccessJson
    }
    Get-UDCalendarEvent @readParameters
}
