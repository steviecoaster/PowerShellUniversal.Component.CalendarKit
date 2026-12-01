# CalendarKit for PowerShell Universal

Custom calendars for PowerShell Universal, powered by CalendarKit Pro 2.0.

## Calendar implementations

- `New-UDCalendar` creates an app-controlled calendar. `New-UDManagedCalendar`
  uses the authenticated API and supports calendar administration.
- `New-UDCalendarKit` and `New-UDManagedCalendarKit` provide the same CalendarKit
  frontend with theme and layout options.

CalendarKit Pro requires the PSU host to provide React 18 or 19. Verify the React
version in your PSU deployment before using these commands.

## Table of contents

- [Getting started](docs/getting-started.md)
- [Authentication and permissions](docs/authentication-and-permissions.md)
- [Permissions walkthrough](docs/calendar-permissions-walkthrough.md)
- [Managed calendar](docs/managed-calendar.md)
- [App-controlled calendar](docs/app-controlled-calendar.md)
- [Stored data](docs/stored-data.md)
- [API reference and PowerShell/curl examples](docs/api-reference.md)
- [Command reference](docs/command-reference.md)
- [Troubleshooting](docs/troubleshooting.md)
- [Development](docs/development.md)
- [License](LICENSE)
