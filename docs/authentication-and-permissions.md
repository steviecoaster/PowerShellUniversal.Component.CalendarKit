# Authentication and permissions

[Back to CalendarKit](../README.md) | [Setup](getting-started.md) | [Screenshot walkthrough](calendar-permissions-walkthrough.md)

## App access and calendar access are separate

There are two gates. A user must pass both:

1. **PSU app security decides whether the user can open the app.** Authentication
   requires sign-in. If the app's Roles field contains entries, the user must
   belong to at least one of those roles.
2. **CalendarKit's API decides which calendars the user can see or change.**
   It uses the signed-in identity, PSU roles, and each calendar's grants.

**Selecting a role in an app's security settings does not assign that role to
anyone.** It is an entry requirement, not a membership assignment or a
per-calendar permission.

For example, with Authentication enabled:

| App's Roles field | Who can open the app? | CalendarKit behavior after entry |
|-------------------|-----------------------|---------------------------------|
| `User`, `Administrator`, `CalendarKit` | Users assigned any one of these roles. Assign ordinary viewers/editors `User`. | `User` grants app entry, not calendar access; the two administrator roles grant global calendar administration. |
| Empty | Do not assume signed-in users can enter; this denied entry in the tested PSU 2026.3.3 deployment. | Calendar API grants do not resolve an app-entry denial. Use an explicit audience allowlist and test it. |
| `CalendarKit`, `Administrator` | Users with either role; both are not required. | Both roles grant administration of every calendar. This is an administrators-only app. |
| `CalendarKitEnterprise` | Users with that customer-defined role. | They can administer every calendar. |
| A customer-defined role such as `CalendarUsers` | Users assigned that role. | The role grants no calendar access by itself; configure calendar grants separately. |

A user with View or Edit permission on a calendar still cannot open an app that
excludes their PSU roles. Likewise, a user with only `CalendarKitEnterprise`
cannot open an app restricted to `CalendarKit` and `Administrator`, even though
CalendarKit recognizes their enterprise role as a global calendar administrator.

**Recommended shared-app configuration:** require authentication, explicitly
allow an ordinary audience role and the required calendar administrator roles,
and assign View/Edit/Manage grants per calendar. The
[walkthrough](calendar-permissions-walkthrough.md) uses `User`,
`Administrator`, and `CalendarKit` for app entry. An alternative is a dedicated
audience role assigned to everyone who needs entry, including calendar
administrators. Do not assign a CalendarKit administrator role just to let
someone open the app.

App restrictions apply to that app, not to the separate `/calendarkit` API.
The API requires authentication and enforces calendar permissions independently.

## Calendar permissions

PSU handles sign-in and supplies the user's identity and roles. CalendarKit stores
the calendar grants in SQLite and checks them on each API request.

There are three permission levels:

| Permission | What it allows |
|------------|----------------|
| View | Read the calendar and its events. |
| Edit | Create, update, and delete events. Includes View. |
| Manage | Change the calendar's metadata and grants, or delete it when allowed. Includes Edit and View. |

Grant access to individual PSU identities, PSU roles, or all authenticated users.
Grants are additive: turning off "all authenticated" access does not remove a
user's access through an explicit user or role grant.

Users in the PSU `Administrator`, `CalendarKit`, or `CalendarKitEnterprise` role
can access and manage all calendars and create new ones. A calendar-specific
manager can manage that calendar, but that grant alone does not allow creating
other calendars. If you use the included `CalendarKit` role, assign it in PSU so
the intended users receive it. It grants CalendarKit management access, not PSU
Administrator permissions.

**The Default calendar initially allows every signed-in user to view and edit.**
Change those grants before using it for a restricted schedule.
The Default calendar cannot be deleted. Other calendars must be empty before
deletion.

Two important distinctions:

- **`-ReadOnly` is a display option, not security.** It hides editing controls.
  Remove Edit and Manage grants if the user must not write through the API.
- **The PowerShell data commands are trusted server-side operations.**
  `Get-UDCalendar`, `Save-UDCalendar`, `Remove-UDCalendar`, and the corresponding
  event commands do not authorize a caller. Do not expose them directly to
  untrusted requests. Use the authenticated API for operations on behalf of users.

## Enterprise group membership

For group-based administration, define a separate `CalendarKitEnterprise` role
in **your PSU repository's** `.universal\roles.ps1`, not in the installed module.
CalendarKit recognizes that role with the same calendar permissions as `CalendarKit`.
The module deliberately does not define it, so your claim mapping remains yours
and is not overwritten when the module is upgraded.

For an identity provider that supplies a `groups` claim:

```powershell
$enterpriseRoleParameters = @{
    Name = 'CalendarKitEnterprise'
    Description = 'Calendar administrators assigned through our identity provider.'
    ClaimType = 'groups'
    ClaimValue = '<replace-with-your-calendar-admin-group-object-id>'
}
New-PSURole @enterpriseRoleParameters
```

Replace the placeholder before using this configuration. In PSU, use
**Secure > Roles > View Claim Information** to find the claim type and value
actually supplied by your identity provider. Windows group mappings may use
a group SID claim rather than `groups`. No custom policy script is required.
Sign out and back in when testing membership changes.

Neither role should use an unconditional `Policy = { $true }`: that would grant
calendar administration to every user whose login evaluates the policy.
Ordinary viewers and editors only need per-calendar grants, not either admin role.
