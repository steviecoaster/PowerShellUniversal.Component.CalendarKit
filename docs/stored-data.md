# Work with stored data from PowerShell

[Back to CalendarKit](../README.md) | [Command reference](command-reference.md) | [API reference](api-reference.md)

Use these commands in trusted administration scripts or jobs. They require
[SQLite and a shared database path](getting-started.md#2-make-sqlite-available-to-psu).

**Data commands do not authorize the caller.** Do not expose them directly to
untrusted requests. Use the authenticated API for operations on behalf of users.

```powershell
$moduleParameters = @{
    Name = 'PowerShellUniversal.Component.CalendarKit'
    ErrorAction = 'Stop'
}
Import-Module @moduleParameters

$calendarParameters = @{
    Calendar = @{
        id = 'user-group'
        name = 'User group'
        color = '#1565c0'
        ViewRoles = @('CalendarReaders')
        EditRoles = @('CalendarEditors')
        ManageRoles = @('CalendarManagers')
    }
}
Save-UDCalendar @calendarParameters

$eventParameters = @{
    CalendarId = 'user-group'
    Mode = 'Create'
    EventData = @{
        title = 'Monthly meeting'
        start = '2026-12-10T18:00:00'
        end = '2026-12-10T19:00:00'
        allDay = $false
    }
}
$event = Save-UDCalendarEvent @eventParameters

$readParameters = @{ CalendarId = 'user-group' }
Get-UDCalendarEvent @readParameters
$removeParameters = @{
    CalendarId = 'user-group'
    Id = $event.id
}
Remove-UDCalendarEvent @removeParameters
```

The role names above are examples; create and assign them in PSU to use those
grants. Calendar creation defaults to `Create` mode and rejects an existing ID.
To change it later, set `Mode = 'Update'` in the splat for `Save-UDCalendar`,
with the full metadata and grants.
**An update replaces grants; it does not merge them.**

`Save-UDCalendarEvent` defaults to `Upsert`. Use `Create` to reject duplicate IDs
or `Update` to require an existing event. Supply the complete event when updating.
Event IDs are unique across all calendars.

Data commands accept `-Path` to override the database location for that call.
They do not automatically refresh open apps.

## Dates

Use ISO 8601 strings for event dates. Include an offset or `Z` for timed events
when the time zone needs to be explicit.

All-day events use date-only strings and an **exclusive end date**. For an event
that occupies December 10 only:

```powershell
@{
    title = 'Conference'
    start = '2026-12-10'
    end = '2026-12-11'
    allDay = $true
}
```

The native editor displays an inclusive end day and converts it to the exclusive
end when saving.

The managed API also stores CalendarKit details such as description, location,
recurrence, guests, reminders, and attachments. These are event data only; the
module does not send invitations or reminders or host uploaded files. Updates
replace the complete event, including its details.
