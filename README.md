# CalendarKit for PowerShell Universal

Custom calendars for PowerShell Universal, powered by CalendarKit Pro 2.0.

Build schedules with native event editing, calendar visibility controls, and
live PSU app palette/font and light/dark mode support (including Chameleon theme
picker changes). Add SQLite persistence and per-calendar
permissions with the managed component, or connect your own backend.

[Get started](docs/getting-started.md) |
[Explore the API](docs/api-reference.md) |
[Permissions walkthrough](docs/calendar-permissions-walkthrough.md)

![CalendarKit week view with sample team schedules, project milestones, and operations events](docs/images/readme-calendar-light.png)

*CalendarKit's native week view and sidebar, captured in PSU with fictional sample data.*

<details>
<summary>See the same schedule in dark mode</summary>

![The same sample schedule following the app's dark theme](docs/images/readme-calendar-dark.png)

*Both screenshots follow the app palette using Chameleon's 1984 theme.*

</details>

## Native editing. Permission-aware calendars.

| Create and edit events | Control who can view and edit |
|:----------------------:|:-----------------------------:|
| [![Native CalendarKit editor for a sample design review with dates, calendar selection, location, guests, and reminders](docs/images/readme-event-editor.png)](docs/managed-calendar.md) | [![Calendar settings with a sample Team members role granted View access](docs/images/readme-permissions.png)](docs/calendar-permissions-walkthrough.md) |
| CalendarKit's built-in editor, with event details stored by the managed API. | Per-calendar View, Edit, and Manage grants, enforced by the authenticated API. |

Guest and reminder fields store data; this module does not send invitations or
notifications. See the [managed calendar guide](docs/managed-calendar.md) for
permission-related UI limitations.

## Calendar implementations

- `New-UDCalendarKit` creates an app-controlled calendar. `New-UDManagedCalendarKit`
  uses the authenticated API and supports calendar administration.

Both commands follow the app theme by default. Choose `-Theme calm`,
`-Theme vivid`, or `-Theme editorial` for a CalendarKit preset instead.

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
