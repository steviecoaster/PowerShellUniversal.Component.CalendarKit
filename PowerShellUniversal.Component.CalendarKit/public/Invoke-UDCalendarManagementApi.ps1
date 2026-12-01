function Invoke-UDCalendarManagementApi {
    <#
.SYNOPSIS
Handles calendar metadata API operations for a PSU endpoint.
.DESCRIPTION
This handler trusts the Identity and Roles supplied by its caller; it does not
authenticate requests itself. Use the included PSU endpoints, which require
authentication, and never take Identity or Roles from client request data.
PSU app tokens can authenticate API clients using a Bearer authorization header.
GET returns accessible calendars and effective permissions; grant details are
visible only to managers. Collection GET returns calendars and canCreate.
POST requires the Administrator, CalendarKit, or CalendarKitEnterprise role.
PUT and DELETE require calendar management permission. The default calendar and
nonempty calendars cannot be deleted. Returns 200, 201, or 204 on success, or 400, 403, 404, 409,
or 500 on failure. Unexpected errors are logged. Requires PSU and sqlite3.
.PARAMETER Method
HTTP method: GET, POST, PUT, or DELETE.
.PARAMETER Body
JSON calendar object for POST or PUT with name, six-digit hex color, and grants.
PUT replaces metadata and all grants; omitted grant fields are cleared.
.PARAMETER Id
Calendar route ID. Required for PUT and DELETE; optional for GET; omitted for POST.
A body ID, when supplied for PUT, must match the route ID.
.PARAMETER Identity
Authenticated identity supplied by PSU, not client request data.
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
Invoke-UDCalendarManagementApi @apiParameters
# Delegates a PSU calendar metadata endpoint request to the handler.
.OUTPUTS
System.Object
    The response produced by New-PSUApiResponse, with JSON except for status 204.
#>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateSet('GET', 'POST', 'PUT', 'DELETE')]
        [string]$Method,

        [Parameter()]
        [AllowEmptyString()]
        [string]$Body,

        [Parameter()]
        [string]$Id,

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
        if ([string]::IsNullOrWhiteSpace($Identity)) {
            throw [System.UnauthorizedAccessException]::new('Access denied.')
        }
        $systemManager = 'CalendarKit' -in $Roles -or 'CalendarKitEnterprise' -in $Roles -or 'Administrator' -in $Roles
        $calendarParameters = @{ Path = $Path }
        $jsonParameters = @{ Json = $Body }
        if ($Method -eq 'GET') {
            if ($Id) {
                $calendarParameters.Id = $Id
                $calendars = @(Get-UDCalendar @calendarParameters)
                if (-not $calendars.Count) {
                    throw [System.Collections.Generic.KeyNotFoundException]::new('Calendar not found.')
                }
            } else {
                $calendars = @(Get-UDCalendar @calendarParameters)
            }
            $visible = @(
                foreach ($calendar in $calendars) {
                    $accessParameters = @{ Calendar = $calendar; Identity = $Identity; Roles = $Roles; Action = 'View' }
                    if (-not (Test-CalendarAccess @accessParameters)) {
                        continue
                    }
                    $accessParameters.Action = 'Manage'
                    $manage = Test-CalendarAccess @accessParameters
                    $accessParameters.Action = 'Edit'
                    $item = [ordered]@{
                        id = $calendar.id
                        name = $calendar.name
                        color = $calendar.color
                        canEdit = (Test-CalendarAccess @accessParameters)
                        canManage = $manage
                    }
                    if ($manage) {
                        foreach ($name in @('AllAuthenticatedView','AllAuthenticatedEdit','ViewUsers','ViewRoles','EditUsers','EditRoles','ManageUsers','ManageRoles')) {
                            $item[$name] = $calendar.$name
                        }
                    }
                    [pscustomobject]$item
                }
            )
            if ($Id) {
                if (-not $visible.Count) {
                    throw [System.UnauthorizedAccessException]::new('Access denied.')
                }
                $result = $visible[0]
            } else {
                $result = @{ canCreate = $systemManager; calendars = $visible }
            }
        } elseif ($Method -eq 'POST') {
            if (-not $systemManager) {
                throw [System.UnauthorizedAccessException]::new('Access denied.')
            }
            if ($Id) {
                throw [System.ArgumentException]::new('POST must target the calendar collection.')
            }
            try { $calendar = ConvertFrom-CalendarJson @jsonParameters }
            catch { throw [System.ArgumentException]::new('A valid JSON calendar object is required.') }
            if ($calendar -isnot [pscustomobject]) {
                throw [System.ArgumentException]::new('A JSON calendar object is required.')
            }
            $saveParameters = @{ Path = $Path; Calendar = $calendar; Mode = 'Create' }
            $result = Save-UDCalendar @saveParameters
            $status = 201
        } else {
            if (-not $Id) {
                throw [System.ArgumentException]::new('Calendar ID is required.')
            }
            $calendarParameters.Id = $Id
            $existing = @(Get-UDCalendar @calendarParameters)
            if (-not $existing.Count) {
                throw [System.Collections.Generic.KeyNotFoundException]::new('Calendar not found.')
            }
            $accessParameters = @{ Calendar = $existing[0]; Identity = $Identity; Roles = $Roles; Action = 'Manage' }
            if (-not (Test-CalendarAccess @accessParameters)) {
                throw [System.UnauthorizedAccessException]::new('Access denied.')
            }
            if ($Method -eq 'DELETE') {
                $calendarParameters.ExpectedAccessJson = $existing[0]._accessJson
                Remove-UDCalendar @calendarParameters
                $status = 204
            } else {
                try { $calendar = ConvertFrom-CalendarJson @jsonParameters }
                catch { throw [System.ArgumentException]::new('A valid JSON calendar object is required.') }
                if ($calendar -isnot [pscustomobject]) {
                    throw [System.ArgumentException]::new('A JSON calendar object is required.')
                }
                if ($calendar.id -and [string]$calendar.id -cne $Id) {
                    throw [System.ArgumentException]::new('Body ID must match the URL ID.')
                }
                $memberParameters = @{ NotePropertyName = 'id'; NotePropertyValue = $Id; Force = $true }
                $calendar | Add-Member @memberParameters
                $saveParameters = @{ Path = $Path; Calendar = $calendar; Mode = 'Update'; ExpectedAccessJson = $existing[0]._accessJson }
                $result = Save-UDCalendar @saveParameters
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
        $errorParameters = @{ Message = "Calendar management API failed: $_"; ErrorAction = 'Continue' }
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
