# CalendarKit quick reference

This reference covers all 14 exported commands. For installation and app setup,
start with the [setup guide](getting-started.md).
For a worked example with real PSU screenshots, see the
[viewer/editor permissions walkthrough](calendar-permissions-walkthrough.md).

## Import and help

After installing the complete built module in PSU:

```powershell
$moduleParameters = @{
    Name = 'PowerShellUniversal.Component.CalendarKit'
    ErrorAction = 'Stop'
}
Import-Module @moduleParameters

$helpParameters = @{ Name = 'New-UDManagedCalendarKit'; Full = $true }
Get-Help @helpParameters
```

## App access is not calendar access

For a shared managed-calendar app:

- Enable **Authentication**.
- Explicitly allow an ordinary audience role and the required calendar
  administrator roles in the app's **Roles** field. The tested walkthrough uses
  `User`, `Administrator`, and `CalendarKit`; both test identities have `User`.
- Use per-calendar **View**, **Edit**, and **Manage** grants.

Do not assume an empty app Roles field allows signed-in users: it denied app
entry on the PSU 2026.3.3 instance used for the walkthrough. If you use
`CalendarKitEnterprise`, also allow that role at app entry.

App Roles are an entry allowlist, not role assignments. Listing `CalendarKit` and
`Administrator` allows either role to enter, but excludes ordinary viewers/editors
and users with only `CalendarKitEnterprise`.

`Administrator`, `CalendarKit`, and customer-defined `CalendarKitEnterprise` each
grant global calendar administration. Ordinary users do not need those roles.
Manage includes Edit and View; Edit includes View. Grants do not bypass app entry
restrictions, and app entry does not grant calendar permissions.

**The Default calendar initially allows all signed-in users to view and edit.**
Change its grants if that is not appropriate. `ReadOnly` only changes the UI;
it does not revoke API permissions.

See [authentication and permissions](authentication-and-permissions.md)
for role assignment and enterprise claim mapping.

## Components and browser updates

Use component commands inside a PSU app. Browser update commands require a PSU
app endpoint context.

The constructors are `New-UDCalendarKit` and `New-UDManagedCalendarKit` only.
The former `New-UDCalendar` and `New-UDManagedCalendar` names and component
registrations have been removed; no compatibility aliases are provided. Update
existing app scripts before deploying this module. Replace `-Locale en-US` with
`-Language en` (or `-Locale fr` with `-Language fr`); `-WeekStartsOn` remains
available on both constructors. When upgrading an existing deployment, remove
the obsolete constructor scripts from the installed module's public folder,
or deploy to a clean module directory rather than overlaying files.

### New-UDCalendarKit and New-UDManagedCalendarKit

All calendar component commands use CalendarKit Pro 2.0. CalendarKit Pro requires
the PSU host to provide React 18 or 19. Calendars follow the PSU light/dark
`data-theme` setting as it changes. Both commands default to `-Theme app`,
which also follows the app's MUI palette and font family, including live Chameleon
ThemePicker changes. Explicit `-Theme calm`, `-Theme vivid`, or `-Theme editorial`
keeps CalendarKit's own palette and typography while still following PSU's
light/dark mode. Existing scripts that explicitly choose a preset keep it.

`New-UDCalendarKit` accepts `Id`, `InitialEvents`, `DefaultView`, `ReadOnly`,
`Height`, `WeekStartsOn`, `Theme`, `Layout`, `Language`, and event callbacks `OnEventAdd`,
`OnEventUpdate`, and `OnEventDelete`. Events stay browser-local unless callbacks
persist them.

Events marked `editable: false` open a read-only details dialog without edit,
duplicate, or delete actions. Their right-click action menu is disabled.
Editable events retain the native CalendarKit editor and action menu.

`New-UDManagedCalendarKit` accepts `Id`, `DefaultView`, `ApiBase`, `ReadOnly`,
`Height`, `WeekStartsOn`, `Theme`, `Layout`, and `Language`. It loads calendars visible to the
authenticated caller, supports calendar metadata management, and persists event
create, update, and delete operations via the existing API. Moving events between
calendars is not supported. API permissions remain authoritative; `ReadOnly` only
changes the UI.

Both use CalendarKit's native view switcher and event editor. Use `WeekStartsOn`
to select the first day of the week and `Language` for English (`en`) or French (`fr`);
managed settings remain in English.
Calendars do not automatically refresh when another client
changes data.
The managed API stores CalendarKit event details including recurrence, guests,
reminders, and location. Reminders and guests are stored as data only: this
module does not send notifications, emails, or invitations.
For an app showing both CalendarKit components, see
[the CalendarKit Pro sample](../demo/calendarkit-pro.ps1). Run it in an authenticated
PSU app after installing the built module and enabling the included API endpoints.

### New-UDManagedCalendarKit

Creates a persistent, permission-aware calendar using the included API.
Requires authentication, SQLite, and the module's automatically loaded endpoints.

| Parameter | Meaning |
|-----------|---------|
| `Id` | Unique component ID; defaults to a GUID. |
| `ApiBase` | API base URL; defaults to `/calendarkit`. |
| `DefaultView` | Initial view; defaults to `week`. |
| `WeekStartsOn` | `0` (Sunday) through `6` (Saturday); defaults to `0`. |
| `Language` | `en` or `fr`; defaults to `en`. |
| `ReadOnly` | Disables editing and hides calendar management/selection controls. |
| `Height` | Height in pixels, 1-10000; omitted defaults to 720. |
| `Theme` | `app` (default) follows the app palette and font family; `calm`, `vivid`, and `editorial` select CalendarKit presets. |
| `Layout` | `classic` (default), `focus`, or `flow`. |

```powershell
$appParameters = @{
    Title = 'Team calendar'
    Content = {
        $calendarParameters = @{
            Id = 'team-calendar'
            DefaultView = 'month'
            Height = 500
        }
        New-UDManagedCalendarKit @calendarParameters
    }
}
New-UDApp @appParameters
```

Only accessible calendars are loaded. The component refreshes after its own
writes, not automatically when other clients change data.

### New-UDCalendarKit

Creates an app-controlled calendar. No SQLite or CalendarKit API is required.
Changes remain browser-local unless your callbacks save them.

`New-UDManagedCalendarKit` also accepts `ReadOnlyEvents` for app-supplied
read-only overlays, such as bookings. They are not persisted through its API.
Leave their `calendarId` unset to keep them visible independently of the sidebar.

Accepts `Id`, `DefaultView`, `WeekStartsOn`, `Language`, `Layout`, `ReadOnly`, `Theme`, and
`Height` as above, plus:

| Parameter | Meaning |
|-----------|---------|
| `InitialEvents` | Initial event array; defaults to empty. |
| `Calendars` | Sidebar definitions with `id`, `label`, `color`, and optional `active`. Events belong to a calendar through `calendarId`. Visibility toggles are browser-local. |
| `ActiveCalendarId` | Default calendar ID for newly created events. |
| `OnEventAdd` | Callback for user-created events. |
| `OnEventUpdate` | Callback for edits, dragging, and resizing. |
| `OnEventDelete` | Callback for deletion. |

Callbacks receive the event in `$EventData`. Update existing records by ID rather
than inserting duplicates.

```powershell
$calendarParameters = @{
    Id = 'meetings'
    InitialEvents = @(
        @{
            id = 'meeting-1'
            title = 'User group'
            start = '2026-12-10T18:00:00'
            end = '2026-12-10T19:00:00'
            allDay = $false
        }
    )
    OnEventAdd = {
        $toastParameters = @{ Message = "Added: $($EventData.title)" }
        Show-UDToast @toastParameters
    }
    OnEventUpdate = {
        $toastParameters = @{ Message = "Updated: $($EventData.title)" }
        Show-UDToast @toastParameters
    }
    OnEventDelete = {
        $toastParameters = @{ Message = "Deleted: $($EventData.id)" }
        Show-UDToast @toastParameters
    }
}
New-UDCalendarKit @calendarParameters
```

These callbacks show notifications only; they do not persist events.

All components use CalendarKit's native view switcher, including in read-only
mode. Available views cannot be restricted with a parameter. Resource/timeline
views are not supported.

### Add-UDCalendarEvent

Pushes one event into an existing `New-UDCalendarKit`. Requires `Id` (the component
ID) and `EventData` (a hashtable or custom object). Generates an event ID if omitted.
Does not save to SQLite or invoke the add callback.

```powershell
$addParameters = @{
    Id = 'meetings'
    EventData = @{
        title = 'Planning'
        start = '2026-12-11T10:00:00'
        end = '2026-12-11T11:00:00'
    }
}
Add-UDCalendarEvent @addParameters
```

### Set-UDCalendarEvent

Replaces the entire displayed event list on a `New-UDCalendarKit`. Requires `Id`
(the component ID) and `Events` (an array). An empty array clears the display.
Does not write to SQLite or invoke callbacks.

```powershell
$refreshParameters = @{
    Id = 'meetings'
    Events = @(Get-UDCalendarEvent)
}
Set-UDCalendarEvent @refreshParameters

$refreshParameters.Events = @()
Set-UDCalendarEvent @refreshParameters
```

The read in this example requires SQLite. These push commands target
`New-UDCalendarKit`, not `New-UDManagedCalendarKit`.

## SQLite data commands

**These are trusted server-side commands. They do not authorize users and do not
refresh open apps.** Use the authenticated API for requests on behalf of users.

All commands below except `Get-UDCalendarDatabasePath` accept an optional `Path`,
defaulting to the path returned by that command. Data operations initialize the
schema when needed. SQLite requires the `sqlite3` executable on the service
account's PATH.

### Get-UDCalendarDatabasePath

Returns `UDCALENDAR_DATABASE_PATH` when set. Otherwise returns
`C:\ProgramData\CalendarKit\CalendarKit.db` on Windows or
`$HOME/CalendarKit/CalendarKit.db` on Linux.
Import secures the default path's directory; the command does not create files.
Per-command `Path` overrides require separately managed filesystem permissions.
No parameters.

```powershell
$databasePath = Get-UDCalendarDatabasePath
```

### Initialize-UDCalendarSqlite

Creates the database directory, schema, and Default calendar if missing.
Accepts `Path`; preserves existing data. Returns no output.

```powershell
$databaseParameters = @{ Path = $databasePath }
Initialize-UDCalendarSqlite @databaseParameters
```

### Get-UDCalendar

Returns calendar metadata and grants, ordered by name and ID.
Accepts `Path` and optional `Id`. Omit `Id` for all calendars. No match produces
no output. Returned objects include the internal `_accessJson` concurrency value.

```powershell
$calendarParameters = @{ Id = 'default' }
Get-UDCalendar @calendarParameters
```

### Save-UDCalendar

Creates or replaces calendar metadata and returns the saved object.

| Parameter | Meaning |
|-----------|---------|
| `Calendar` | Required hashtable or custom object containing metadata and grants. |
| `Mode` | `Create` (default) or `Update`. Create rejects existing IDs; Update requires one. |
| `Path` | Database path. |
| `ExpectedAccessJson` | Internal concurrency guard; see below. |

`name` is required (1-100 characters), as is a six-digit hex `color`. An optional
`id` contains 1-128 letters, digits, hyphens, or underscores; Create generates it
if omitted.

Grant fields are `AllAuthenticatedView`, `AllAuthenticatedEdit` (booleans),
`ViewUsers`, `ViewRoles`, `EditUsers`, `EditRoles`, `ManageUsers`, and `ManageRoles`
(arrays of names).

```powershell
$saveParameters = @{
    Mode = 'Create'
    Calendar = @{
        id = 'team'
        name = 'Team'
        color = '#1565c0'
        ViewRoles = @('Readers')
        EditRoles = @('Editors')
        ManageRoles = @('Managers')
    }
}
Save-UDCalendar @saveParameters
```

**Update replaces all grants.** Omitted arrays become empty and omitted flags
become false. Supply the complete desired metadata and grants.

### Remove-UDCalendar

Deletes an empty non-default calendar. Requires `Id`; accepts `Path` and
`ExpectedAccessJson`. Throws for missing or nonempty calendars and for `default`.
Returns no output.

```powershell
$removeParameters = @{ Id = 'team' }
Remove-UDCalendar @removeParameters
```

### Get-UDCalendarEvent

Returns stored events ordered by start and ID. Accepts `Path`, `CalendarId`
(defaults to `default`), optional event `Id`, and `ExpectedAccessJson`.
No match produces no output. Each event includes an opaque version for
conditional PATCH requests.

```powershell
$readParameters = @{ CalendarId = 'default' }
$events = @(Get-UDCalendarEvent @readParameters)
```

### Save-UDCalendarEvent

Creates or replaces an event and returns the saved object.

| Parameter | Meaning |
|-----------|---------|
| `EventData` | Required event hashtable or custom object. |
| `Mode` | `Upsert` (default), `Create`, or `Update`. |
| `CalendarId` | Existing calendar ID; defaults to `default`. |
| `Path` | Database path. |
| `ExpectedAccessJson` | Internal concurrency guard. |
| `ExpectedVersion` | Optional update guard; rejects writes when the event version has changed. |

Create rejects existing IDs; Update requires an existing event in that calendar.
Supply the complete event when updating. IDs are unique across all calendars;
this command does not move an event between calendars.

```powershell
$saveParameters = @{
    CalendarId = 'default'
    Mode = 'Create'
    EventData = @{
        title = 'User-group meeting'
        start = '2026-12-10T18:00:00Z'
        end = '2026-12-10T19:00:00Z'
        allDay = $false
        extendedProps = @{ location = 'Online' }
    }
}
$event = Save-UDCalendarEvent @saveParameters
```

### Remove-UDCalendarEvent

Deletes an event and its membership record. Requires event `Id`; accepts `Path`,
`CalendarId` (defaults to `default`), and `ExpectedAccessJson`. Throws when the
event does not exist in that calendar. Returns no output.

```powershell
$removeParameters = @{
    CalendarId = 'default'
    Id = $event.id
}
Remove-UDCalendarEvent @removeParameters
```

### Concurrency guards

`ExpectedAccessJson` is used internally by the API to reject operations if grants
change after authorization. Pass the exact `_accessJson` previously read from
`Get-UDCalendar`. For `Save-UDCalendar`, this guard applies to Update.
It is **not an authorization check** and ordinary administration scripts can omit it.

## Event fields and dates

| Field | Meaning |
|-------|---------|
| `id` | Stable event ID. Generated by event save/add commands when omitted. |
| `title` | Required for persisted events. |
| `start` | Required for persisted events; ISO 8601 date or timestamp. |
| `end` | Optional; must follow start when supplied. |
| `allDay` | Boolean; defaults to false when omitted during persistence. |
| `extendedProps` | Additional event metadata. |

For timed events, use an offset or `Z` when the time zone must be explicit.
All-day end dates are **exclusive**: December 10 only is start `2026-12-10`,
end `2026-12-11`, with `allDay = $true`. The editor shows an inclusive end day.

## API handlers

These exported handlers are intended for PSU endpoints, not for rendering app
content. The module ships the endpoint definitions; normally you do not call the
handlers yourself.

They return `New-PSUApiResponse` results: 200 for reads/updates, 201 for creation,
204 for deletion; errors use 400, 403, 404, 409, or 500. Unexpected errors are
logged. Supply identity and roles from PSU, never from untrusted request data.

### Invoke-UDCalendarApi

Authorizes and handles event requests. GET requires View; writes require Edit.

| Parameter | Meaning |
|-----------|---------|
| `Method` | Required: `GET`, `POST`, `PUT`, `PATCH`, or `DELETE`. |
| `Identity` | Required authenticated caller identity; blank identities are denied. |
| `Roles` | Caller roles; defaults to empty. |
| `Body` | JSON event object for POST/PUT; JSON Merge Patch with the current version for PATCH. |
| `Id` | Event route ID; required for PUT/PATCH/DELETE, optional for GET, omitted for POST. |
| `CalendarId` | Calendar route ID; defaults to `default`. |
| `Path` | Database path. |

PATCH preserves omitted fields and fails with 409 when the supplied version is
stale. PUT remains an unconditional replacement. See the [API reference](api-reference.md)
for merge rules and an example.

Inside a PSU endpoint:

```powershell
$apiParameters = @{
    Method = $Method
    Body = $Body
    Id = $Id
    CalendarId = $CalendarId
    Identity = $Identity
    Roles = @($Roles)
}
Invoke-UDCalendarApi @apiParameters
```

### Invoke-UDCalendarManagementApi

Authorizes calendar metadata requests. GET lists accessible calendars; collection
GET returns `calendars` and `canCreate`. POST requires a global calendar
administrator. PUT/DELETE require Manage. Grants are exposed only to managers.

Accepts required `Method` and `Identity`, optional `Roles`, `Body`, calendar route
`Id`, and `Path`. Methods and ID requirements match the event handler, but it does
not have a `CalendarId` parameter. PUT replaces metadata and grants.

```powershell
$apiParameters = @{
    Method = $Method
    Body = $Body
    Id = $CalendarId
    Identity = $Identity
    Roles = @($Roles)
}
Invoke-UDCalendarManagementApi @apiParameters
```

See the [API routes](api-reference.md) for URLs and request details.
