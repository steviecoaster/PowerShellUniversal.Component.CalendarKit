# Supply your own events

[Back to CalendarKit](../README.md) | [Command reference](command-reference.md)

`New-UDCalendarKit` needs neither SQLite nor the CalendarKit API. Your app supplies
the events and decides what happens when they change. This is a complete
app with an event tomorrow:

```powershell
$moduleParameters = @{
    Name = 'PowerShellUniversal.Component.CalendarKit'
    ErrorAction = 'Stop'
}
Import-Module @moduleParameters

$appParameters = @{
    Title = 'Meeting schedule'
    Content = {
        $start = (Get-Date).Date.AddDays(1).AddHours(18)
        $events = @(
            @{
                id = 'user-group'
                title = 'User-group meeting'
                start = $start.ToString('o')
                end = $start.AddHours(1).ToString('o')
                allDay = $false
            }
        )

        $calendarParameters = @{
            Id = 'meetings'
            InitialEvents = $events
            DefaultView = 'week'
            OnEventAdd = {
                $toastParameters = @{ Message = "Added: $($EventData.title)" }
                Show-UDToast @toastParameters
            }
            OnEventUpdate = {
                $toastParameters = @{ Message = "Changed: $($EventData.title)" }
                Show-UDToast @toastParameters
            }
            OnEventDelete = {
                $toastParameters = @{ Message = "Deleted: $($EventData.id)" }
                Show-UDToast @toastParameters
            }
        }
        New-UDCalendarKit @calendarParameters
    }
}
New-UDApp @appParameters
```

Those callbacks demonstrate the events; **toasts do not save anything**. Without
your own persistence, reloading the component restores its initial data. Each
callback receives the event in `$EventData`. Use the update callback to update
the existing record by ID, not insert another one.

If you want automatic API/SQLite persistence instead, use the
[managed calendar](managed-calendar.md).

## Push browser updates

From a PSU app endpoint, you can also push data into an existing `New-UDCalendarKit`:

```powershell
$addParameters = @{
    Id = 'meetings'
    EventData = @{
        id = 'planning'
        title = 'Planning meeting'
        start = '2026-12-10T10:00:00'
        end = '2026-12-10T11:00:00'
    }
}
Add-UDCalendarEvent @addParameters

# Replace the whole displayed list, or clear it.
$refreshParameters = @{
    Id = 'meetings'
    Events = @(Get-UDCalendarEvent)
}
Set-UDCalendarEvent @refreshParameters
$refreshParameters.Events = @()
Set-UDCalendarEvent @refreshParameters
```

These are browser updates, not database writes, and they do not invoke event
callbacks. The `Get-UDCalendarEvent` line requires SQLite; it reads persisted
events from the Default calendar.

See [display options](managed-calendar.md#display-options) for shared view and
layout settings, and [stored data and dates](stored-data.md#dates) for timed and
all-day event formats.
