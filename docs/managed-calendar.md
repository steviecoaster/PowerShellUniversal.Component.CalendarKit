# Using the managed calendar

[Back to CalendarKit](../README.md) | [Setup](getting-started.md) | [Permissions](authentication-and-permissions.md)

`New-UDManagedCalendar` handles API requests and SQLite persistence for you.
CalendarKit's sidebar lets users toggle calendar visibility. Only accessible
calendars are loaded, and editing controls follow the user's permissions.

CalendarKit does not expose per-event editor permissions. When a user has both
editable and view-only calendars, the native editor can still show actions for a
view-only event; attempted changes are rejected and an error is displayed. The
API enforces access independently. The native calendar selector may also show
calendars without edit access; selecting one for a new event is rejected. Moving
an existing event between calendars is not supported.

- Select a date or time range to create an event. In CalendarKit's event form,
  choose any calendar where you have Edit or Manage permission. If no calendar
  is chosen, the first editable calendar is used. A hidden calendar can still be
  selected, but its events remain hidden until you enable its sidebar checkbox.
- Click an event to edit or delete it.
- Drag an event to reschedule it; resize it to change its duration.
- Use the gear icon for calendar settings and grants.

The managed component saves changes through the API and reloads its data after
its own writes. It does **not** push external changes to every open browser.
Reload the app to see changes made by another client.

## Calendar settings

Choose a calendar from the settings drop-down and click **Manage Selected**,
or choose **New calendar** if you have global calendar administration access.
Native PSU tabs separate General settings from View, Edit, and Manage
permissions. Placeholders explain user/role entry. Switching tabs preserves
unsaved input, and Save applies all tabs together.

Action buttons remain visible on smaller screens. CalendarKit keeps native
outlined-control labels above their fields and closes the unused label notch,
avoiding gaps in the outline across PSU themes. The settings dialogs follow the
active CalendarKit scheduler's colors and typography; their administration
controls remain PSU components. Calendars follow the PSU app's light/dark theme
when PSU exposes it as a `data-theme` attribute. Otherwise CalendarKit's native
theme detection applies.

See the [permissions walkthrough](calendar-permissions-walkthrough.md) for
screenshots and a complete viewer/editor setup.

## Display a read-only calendar in a card

Inside your app's content:

```powershell
$cardParameters = @{
    Title = 'Team schedule'
    Content = {
        $calendarParameters = @{
            Id = 'schedule'
            ReadOnly = $true
            DefaultView = 'month'
            Height = 450
        }
        New-UDManagedCalendar @calendarParameters
    }
}
New-UDCard @cardParameters
```

Read-only mode hides calendar selection, settings, and event editing; the native
sidebar still allows users to toggle visibility of accessible calendars.
**It does not revoke API permissions.** Remove Edit and Manage grants to prevent
writes through the API.

## Display options

Both `New-UDManagedCalendar` and `New-UDCalendar` accept `-DefaultView`,
`-WeekStartsOn`, `-Locale`, and `-Height`. View names are `month`, `week`, `day`,
and `agenda`. CalendarKit's native view switcher offers all four views.
Height is in pixels; omit it for the 720-pixel default. Supported locales are
`en-US` and `fr`.

See the [command reference](command-reference.md#components-and-browser-updates)
for the full parameter list and [stored data and dates](stored-data.md#dates)
for timed and all-day event formats.
