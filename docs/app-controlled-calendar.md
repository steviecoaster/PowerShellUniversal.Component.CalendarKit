# Save events with New-UDCalendarKit

[Back to CalendarKit](../README.md)

This example gives you a calendar that saves your changes. Create, edit, and
delete events using the calendar's own controls.

## 1. Before you start

[Install the module and SQLite](getting-started.md#1-build-and-install-the-module)
on your PSU server. The account running PSU must be able to run `sqlite3` and
write to the database folder.

By default, events are saved to
`C:\ProgramData\CalendarKit\CalendarKit.db` on Windows or
`$HOME/CalendarKit/CalendarKit.db` on Linux, unless you have
[configured another location](getting-started.md#2-make-sqlite-available-to-psu).

**Only give trusted people access to this app.** Everyone with access can edit
all its events. For different permissions per user, use
[New-UDManagedCalendarKit](managed-calendar.md) instead.

## 2. Paste this into your PSU app script

```powershell
Import-Module PowerShellUniversal.Component.CalendarKit
Initialize-UDCalendarSqlite

New-UDApp -Title 'Team schedule' -Content {
    $calendar = @{
        Id = 'team-schedule'
        InitialEvents = @(Get-UDCalendarEvent)
        OnEventAdd = {
            try {
                $null = Save-UDCalendarEvent -Mode Create -EventData $EventData
            } catch {
                Show-UDToast -Message "Could not save event: $($_.Exception.Message)"
            }
            Set-UDCalendarEvent -Id 'team-schedule' -Events @(Get-UDCalendarEvent)
        }
        OnEventUpdate = {
            try {
                $null = Save-UDCalendarEvent -Mode Update -EventData $EventData
            } catch {
                Show-UDToast -Message "Could not save changes: $($_.Exception.Message)"
            }
            Set-UDCalendarEvent -Id 'team-schedule' -Events @(Get-UDCalendarEvent)
        }
        OnEventDelete = {
            try {
                Remove-UDCalendarEvent -Id $EventData.id
            } catch {
                Show-UDToast -Message "Could not delete event: $($_.Exception.Message)"
            }
            Set-UDCalendarEvent -Id 'team-schedule' -Events @(Get-UDCalendarEvent)
        }
    }
    New-UDCalendarKit @calendar
}
```

That's the complete app. No separate API or extra buttons are needed.

## 3. Try it

1. Open the app. The calendar starts empty if you have no saved events.
2. Click **Create**, enter a meeting, and save it.
3. Reload the page. Your meeting should still be there.
4. Edit or delete it, then reload again to check that change was saved too.

## What the commands do

- `Get-UDCalendarEvent` loads your saved meetings.
- `Save-UDCalendarEvent` saves a new meeting or an edit.
- `Remove-UDCalendarEvent` deletes a meeting.
- `Set-UDCalendarEvent` refreshes the calendar from the saved meetings.

`$EventData` is the meeting you just created, edited, or deleted.
The `OnEvent...` blocks run automatically when you make those changes.
If saving fails, the app shows an error and puts the calendar back to its saved
state.

You do not need `Add-UDCalendarEvent` for this example.
To see changes made by someone in another browser, reload the page.
