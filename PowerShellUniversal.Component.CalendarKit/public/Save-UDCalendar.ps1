function Save-UDCalendar {
    <#
.SYNOPSIS
Creates or replaces persisted calendar metadata and grants.
.DESCRIPTION
Validates and stores a calendar. Updates replace all grants rather than merging;
omitted booleans become false and omitted grant arrays become empty. This trusted
operation does not authorize users. Use Invoke-UDCalendarManagementApi for user
requests. Requires sqlite3 and initializes the database when needed.
.PARAMETER Path
SQLite database path. Defaults to Get-UDCalendarDatabasePath.
.PARAMETER Calendar
Hashtable or custom object with name (1-100 characters), six-digit hex color,
and optional id (1-128 letters, digits, hyphens, or underscores).
Create generates an ID if omitted. Grants are AllAuthenticatedView and
AllAuthenticatedEdit booleans and ViewUsers, ViewRoles, EditUsers, EditRoles,
ManageUsers, and ManageRoles arrays of nonempty names up to 256 characters.
.PARAMETER Mode
Create (default) requires a new ID; Update requires an existing calendar ID.
.PARAMETER ExpectedAccessJson
Internal update concurrency guard containing the previously read _accessJson.
An access mismatch throws UnauthorizedAccessException; it is not authorization.
.EXAMPLE
$calendarParameters = @{
    Calendar = @{
        id = 'team'
        name = 'Team'
        color = '#1565c0'
        ViewRoles = @('Readers')
    }
}
Save-UDCalendar @calendarParameters
# Creates a calendar viewable by the Readers role.
.OUTPUTS
System.Management.Automation.PSCustomObject
    Saved calendar metadata and normalized grants.
#>
    [CmdletBinding()]
    param(
        [Parameter()]
        [string]$Path = (Get-UDCalendarDatabasePath),

        [Parameter(Mandatory)]
        $Calendar,

        [Parameter()]
        [ValidateSet('Create', 'Update')]
        [string]$Mode = 'Create',

        [Parameter()]
        [string]$ExpectedAccessJson
    )
    if ($Calendar -isnot [System.Collections.IDictionary] -and $Calendar -isnot [pscustomobject]) {
        throw [System.ArgumentException]::new('Calendar must be an object.')
    }
    $serializeParameters = @{ InputObject = $Calendar; Depth = 10; Compress = $true }
    $jsonParameters = @{ Json = (ConvertTo-Json @serializeParameters) }
    $calendarObject = ConvertFrom-CalendarJson @jsonParameters
    if (-not $calendarObject.id -and $Mode -eq 'Create') {
        $memberParameters = @{ NotePropertyName = 'id'; NotePropertyValue = [guid]::NewGuid().ToString(); Force = $true }
        $calendarObject | Add-Member @memberParameters
    }
    if ($calendarObject.id -isnot [string] -or [string]::IsNullOrWhiteSpace($calendarObject.id) -or
        $calendarObject.id -notmatch '^[A-Za-z0-9_-]{1,128}$') {
        throw [System.ArgumentException]::new('Calendar ID must contain only letters, digits, hyphens or underscores.')
    }
    if ($calendarObject.name -isnot [string] -or [string]::IsNullOrWhiteSpace($calendarObject.name) -or $calendarObject.name.Length -gt 100) {
        throw [System.ArgumentException]::new('A calendar name of at most 100 characters is required.')
    }
    if ($calendarObject.color -isnot [string] -or $calendarObject.color -notmatch '^#[0-9a-fA-F]{6}$') {
        throw [System.ArgumentException]::new('Calendar color must be a six-digit hex color.')
    }
    $access = [ordered]@{}
    foreach ($name in @('AllAuthenticatedView', 'AllAuthenticatedEdit')) {
        $value = $calendarObject.$name
        if ($null -ne $value -and $value -isnot [bool]) {
            throw [System.ArgumentException]::new("$name must be a boolean.")
        }
        $access[$name] = [bool]$value
    }
    foreach ($name in @('ViewUsers', 'ViewRoles', 'EditUsers', 'EditRoles', 'ManageUsers', 'ManageRoles')) {
        $value = $calendarObject.$name
        if ($null -ne $value -and $value -isnot [array]) {
            throw [System.ArgumentException]::new("$name must be an array of names.")
        }
        $names = if ($null -eq $value) {
            @()
        } else {
            @($value)
        }
        $filterParameters = @{ FilterScript = { $null -eq $_ -or $_ -isnot [string] -or [string]::IsNullOrWhiteSpace($_) -or $_.Length -gt 256 } }
        if (@($names | Where-Object @filterParameters).Count) {
            throw [System.ArgumentException]::new("$name contains an invalid name.")
        }
        $selectParameters = @{ Unique = $true }
        $access[$name] = @($names | Select-Object @selectParameters)
    }
    $literalParameters = @{ Value = $calendarObject.id }
    $id = ConvertTo-CalendarSqlLiteral @literalParameters
    $literalParameters.Value = $calendarObject.name.Trim()
    $name = ConvertTo-CalendarSqlLiteral @literalParameters
    $literalParameters.Value = $calendarObject.color
    $color = ConvertTo-CalendarSqlLiteral @literalParameters
    $serializeParameters.InputObject = $access
    $literalParameters.Value = ConvertTo-Json @serializeParameters
    $accessSql = ConvertTo-CalendarSqlLiteral @literalParameters
    $initializeParameters = @{ Path = $Path }
    Initialize-UDCalendarSqlite @initializeParameters
    $guard = if ($PSBoundParameters.ContainsKey('ExpectedAccessJson')) {
        $literalParameters.Value = $ExpectedAccessJson
        "EXISTS(SELECT 1 FROM calendars WHERE id=$id AND access_json=$(ConvertTo-CalendarSqlLiteral @literalParameters))"
    } else {
        '1'
    }
    $query = if ($Mode -eq 'Create') {
        "INSERT INTO calendars(id,name,color,access_json) VALUES($id,$name,$color,$accessSql) ON CONFLICT(id) DO NOTHING; SELECT changes() AS changed;"
    } else {
        "BEGIN IMMEDIATE; CREATE TEMP TABLE access_guard(allowed INTEGER); INSERT INTO access_guard VALUES($guard); UPDATE calendars SET name=$name,color=$color,access_json=$accessSql WHERE id=$id AND (SELECT allowed FROM access_guard)=1; SELECT changes() AS changed,(SELECT allowed FROM access_guard) AS allowed; COMMIT;"
    }
    $sqliteParameters = @{ Path = $Path; Query = $query }
    $result = @(Invoke-CalendarSqlite @sqliteParameters)
    if ($Mode -eq 'Update' -and $result.Count -eq 1 -and $result[0].allowed -ne 1) {
        throw [System.UnauthorizedAccessException]::new('Calendar access changed. Retry the request.')
    }
    if ($result.Count -ne 1 -or $result[0].changed -ne 1) {
        if ($Mode -eq 'Create') {
            throw [System.InvalidOperationException]::new('Calendar already exists.')
        }
        throw [System.Collections.Generic.KeyNotFoundException]::new('Calendar not found.')
    }
    $saved = [ordered]@{ id = $calendarObject.id; name = $calendarObject.name.Trim(); color = $calendarObject.color }
    foreach ($key in $access.Keys) {
        $saved[$key] = $access[$key]
    }
    [pscustomobject]$saved
}
