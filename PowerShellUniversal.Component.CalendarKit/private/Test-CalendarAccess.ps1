function Test-CalendarAccess {
    <#
.SYNOPSIS
Evaluates a caller's effective calendar permission.
.DESCRIPTION
Denies blank identities. Administrator, CalendarKit, and CalendarKitEnterprise
roles have all permissions.
Manage grants include Edit and View; Edit grants include View. Authenticated-user,
individual-user, and role grants are evaluated without changing the calendar.
.PARAMETER Calendar
Calendar object containing authenticated-user flags and user and role grant arrays.
.PARAMETER Identity
Authenticated caller name. Null, empty, and whitespace identities are denied.
.PARAMETER Roles
Authenticated caller's role names.
.PARAMETER Action
Permission to evaluate: View, Edit, or Manage.
.EXAMPLE
$accessParameters = @{
    Calendar = $calendar
    Identity = 'alex'
    Roles = @('Readers')
    Action = 'View'
}
Test-CalendarAccess @accessParameters
# Checks whether the caller can view the supplied calendar.
.OUTPUTS
System.Boolean
    True when the caller has the requested permission; otherwise false.
#>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        $Calendar,

        [Parameter(Mandatory)]
        [AllowNull()]
        [AllowEmptyString()]
        [string]$Identity,

        [Parameter()]
        [string[]]$Roles = @(),

        [Parameter(Mandatory)]
        [ValidateSet('View', 'Edit', 'Manage')]
        [string]$Action
    )

    if ([string]::IsNullOrWhiteSpace($Identity)) {
        return $false
    }

    $isManager = 'CalendarKit' -in $Roles -or 'CalendarKitEnterprise' -in $Roles -or 'Administrator' -in $Roles
    $roleFilter = @{ FilterScript = { $_ -in $Roles } }
    if ($Action -eq 'Manage') {
        return [bool]($isManager -or $Identity -in @($Calendar.ManageUsers) -or
            @($Calendar.ManageRoles | Where-Object @roleFilter).Count)
    }

    if ($Action -eq 'Edit') {
        return [bool]($isManager -or $Identity -in @($Calendar.ManageUsers) -or
            @($Calendar.ManageRoles | Where-Object @roleFilter).Count -or
            $Calendar.AllAuthenticatedEdit -or
            $Identity -in @($Calendar.EditUsers) -or
            @($Calendar.EditRoles | Where-Object @roleFilter).Count)
    }

    return [bool]($isManager -or $Identity -in @($Calendar.ManageUsers) -or
        @($Calendar.ManageRoles | Where-Object @roleFilter).Count -or
        $Calendar.AllAuthenticatedView -or
        $Calendar.AllAuthenticatedEdit -or
        $Identity -in @($Calendar.ViewUsers) -or
        $Identity -in @($Calendar.EditUsers) -or
        @($Calendar.ViewRoles | Where-Object @roleFilter).Count -or
        @($Calendar.EditRoles | Where-Object @roleFilter).Count)
}
