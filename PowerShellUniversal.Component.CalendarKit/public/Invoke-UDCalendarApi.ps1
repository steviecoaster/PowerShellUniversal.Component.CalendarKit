function Invoke-UDCalendarApi {
    <#
.SYNOPSIS
Handles calendar event API operations for a PSU endpoint.
.DESCRIPTION
This handler trusts the Identity and Roles supplied by its caller; it does not
authenticate requests itself. Use the included PSU endpoints, which require
authentication, and never take Identity or Roles from client request data.
PSU app tokens can authenticate API clients using a Bearer authorization header.
Requires view permission for GET and edit permission for writes. Reads collections
or individual events, creates events with POST, replaces events with PUT, and
applies JSON Merge Patch with PATCH, and deletes events with DELETE. PATCH requires
the current event version in its body and returns 409 if that version is stale.
Returns PSU responses with status 200, 201, or 204
on success and 400, 403, 404, 409, or 500 on failure. Unexpected errors are logged.
Requires the PSU API runtime and sqlite3.
.PARAMETER Method
HTTP method: GET, POST, PUT, PATCH, or DELETE.
.PARAMETER Body
JSON event object for POST or PUT. Requires title and start; supports id, end,
allDay, extendedProps, and CalendarKit event details. All-day end dates are exclusive.
PUT replaces the event. PATCH accepts a JSON Merge Patch object with the current
version. Omitted fields are unchanged; null removes optional fields, nested
objects merge recursively, and arrays replace the previous array.
.PARAMETER Id
Event route ID. Required for PUT, PATCH, and DELETE; optional for GET; omitted for POST.
A body ID, when supplied for PUT, must match the route ID.
.PARAMETER CalendarId
Calendar route ID. Defaults to default.
.PARAMETER Identity
Authenticated identity supplied by PSU, not by client request data.
Null, empty, or whitespace identities are denied.
.PARAMETER Roles
Role names supplied by PSU for the authenticated caller.
.PARAMETER Path
SQLite database path. Defaults to Get-UDCalendarDatabasePath.
.EXAMPLE
$apiParameters = @{
    Method = $Method
    Body = $Body
    Id = $Id
    Identity = $Identity
    Roles = @($Roles)
}
Invoke-UDCalendarApi @apiParameters
# Delegates a PSU event endpoint request to the API handler.
.OUTPUTS
System.Object
    The response produced by New-PSUApiResponse, with JSON except for status 204.
#>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('GET', 'POST', 'PUT', 'PATCH', 'DELETE')]
        [string]$Method,

        [Parameter()]
        [AllowEmptyString()]
        [string]$Body,

        [Parameter()]
        [string]$Id,

        [Parameter()]
        [string]$CalendarId = 'default',

        [Parameter(Mandatory)]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Identity,

        [Parameter()]
        [string[]]$Roles = @(),

        [Parameter()]
        [string]$Path = (Get-UDCalendarDatabasePath)
    )
    $status = 200
    try {
        $calendarParameters = @{ Path = $Path; Id = $CalendarId }
        $calendar = @(Get-UDCalendar @calendarParameters)
        if ($calendar.Count -ne 1) {
            throw [System.Collections.Generic.KeyNotFoundException]::new('Calendar not found.')
        }
        $required = if ($Method -eq 'GET') {
            'View'
        } else {
            'Edit'
        }
        $accessParameters = @{ Calendar = $calendar[0]; Identity = $Identity; Roles = $Roles; Action = $required }
        if (-not (Test-CalendarAccess @accessParameters)) {
            throw [System.UnauthorizedAccessException]::new('Access denied.')
        }
        $accessJson = $calendar[0]._accessJson
        $eventParameters = @{ Path = $Path; CalendarId = $CalendarId; ExpectedAccessJson = $accessJson }
        switch ($Method) {
            'GET' {
                if ($Id) {
                    $eventParameters.Id = $Id
                    $event = @(Get-UDCalendarEvent @eventParameters)
                    if ($event.Count -eq 0) {
                        throw [System.Collections.Generic.KeyNotFoundException]::new('Event not found.')
                    }
                    $result = $event[0]
                } else {
                    $result = @(Get-UDCalendarEvent @eventParameters)
                }
            }
            { $_ -in 'POST', 'PUT', 'PATCH' } {
                if ([string]::IsNullOrWhiteSpace($Body)) {
                    throw [System.ArgumentException]::new('A JSON event object is required.')
                }
                $jsonParameters = @{ Json = $Body }
                try { $event = ConvertFrom-CalendarJson @jsonParameters }
                catch { throw [System.ArgumentException]::new('The request body must be valid JSON.') }
                if ($event -isnot [pscustomobject]) {
                    throw [System.ArgumentException]::new('The request body must be a JSON object.')
                }
                if ($Method -eq 'POST') {
                    if ($Id) {
                        throw [System.ArgumentException]::new('POST must target the event collection.')
                    }
                    $eventParameters.EventData = $event
                    $eventParameters.Mode = 'Create'
                    $result = Save-UDCalendarEvent @eventParameters
                    $status = 201
                } elseif ($Method -eq 'PUT') {
                    if (-not $Id) {
                        throw [System.ArgumentException]::new('PUT requires an event ID in the URL.')
                    }
                    if ($event.id -and [string]$event.id -cne $Id) {
                        throw [System.ArgumentException]::new('Body ID must match the URL ID.')
                    }
                    $memberParameters = @{ NotePropertyName = 'id'; NotePropertyValue = $Id; Force = $true }
                    $event | Add-Member @memberParameters
                    $eventParameters.EventData = $event
                    $eventParameters.Mode = 'Update'
                    $result = Save-UDCalendarEvent @eventParameters
                } else {
                    if (-not $Id) {
                        throw [System.ArgumentException]::new('PATCH requires an event ID in the URL.')
                    }
                    $version = $event.version
                    if ($version -isnot [string] -or $version -notmatch '^[a-f0-9]{32}$') {
                        throw [System.ArgumentException]::new('PATCH requires the current event version.')
                    }
                    $permitted = @('version', 'title', 'start', 'end', 'allDay', 'extendedProps',
                        'description', 'location', 'color', 'resourceId', 'type', 'icon', 'draggable',
                        'resizable', 'attachments', 'guests', 'reminders', 'place', 'recurrence')
                    foreach ($property in $event.PSObject.Properties) {
                        if ($property.Name -cnotin $permitted) {
                            throw [System.ArgumentException]::new("Unsupported PATCH field: $($property.Name).")
                        }
                    }
                    $eventParameters.Id = $Id
                    $existing = @(Get-UDCalendarEvent @eventParameters)
                    if ($existing.Count -ne 1) {
                        throw [System.Collections.Generic.KeyNotFoundException]::new('Event not found.')
                    }
                    if ($existing[0].version -cne $version) {
                        throw [System.InvalidOperationException]::new('Event changed. Reload and retry.')
                    }
                    $event.PSObject.Properties.Remove('version')
                    $serializeParameters = @{ InputObject = $existing[0]; Depth = 20; Compress = $true; ErrorAction = 'Stop' }
                    $literalParameters = @{ Value = (ConvertTo-Json @serializeParameters) }
                    $originalSql = ConvertTo-CalendarSqlLiteral @literalParameters
                    $serializeParameters.InputObject = $event
                    $literalParameters.Value = ConvertTo-Json @serializeParameters
                    $patchSql = ConvertTo-CalendarSqlLiteral @literalParameters
                    $sqliteParameters = @{ Path = $Path; Query = "SELECT json_patch($originalSql,$patchSql) AS merged;" }
                    $merged = @(Invoke-CalendarSqlite @sqliteParameters)
                    $jsonParameters.Json = $merged[0].merged
                    $eventParameters.Remove('Id')
                    $eventParameters.EventData = ConvertFrom-CalendarJson @jsonParameters
                    $eventParameters.Mode = 'Update'
                    $eventParameters.ExpectedVersion = $version
                    $result = Save-UDCalendarEvent @eventParameters
                }
            }
            'DELETE' {
                if (-not $Id) {
                    throw [System.ArgumentException]::new('DELETE requires an event ID in the URL.')
                }
                $eventParameters.Id = $Id
                Remove-UDCalendarEvent @eventParameters
                $status = 204
                $result = $null
            }
        }
    } catch [System.UnauthorizedAccessException] {
        $status = 403
        $result = @{ error = 'Access denied.' }
    } catch [System.ArgumentException] {
        $status = 400
        $result = @{ error = $_.Exception.Message }
    } catch [System.Collections.Generic.KeyNotFoundException] {
        $status = 404
        $result = @{ error = $_.Exception.Message }
    } catch [System.InvalidOperationException] {
        $status = 409
        $result = @{ error = $_.Exception.Message }
    } catch {
        $errorParameters = @{ Message = "Calendar API failed: $_"; ErrorAction = 'Continue' }
        Write-Error @errorParameters
        $status = 500
        $result = @{ error = 'Calendar operation failed. Check the PSU logs.' }
    }
    $responseParameters = @{ StatusCode = $status }
    if ($status -eq 204) {
        return New-PSUApiResponse @responseParameters
    }
    $serializeParameters = @{ InputObject = $result; Depth = 20; Compress = $true; ErrorAction = 'Stop' }
    $responseParameters.ContentType = 'application/json'
    $responseParameters.Body = ConvertTo-Json @serializeParameters
    New-PSUApiResponse @responseParameters
}
