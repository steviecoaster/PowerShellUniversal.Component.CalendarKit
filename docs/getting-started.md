# Set up a shared calendar

[Back to CalendarKit](../README.md) | [Authentication and permissions](authentication-and-permissions.md)

This guide walks you through building CalendarKit from source, installing it in
PowerShell Universal (PSU), and creating a shared calendar app.

First, build and install the module. Then make SQLite available to PSU, check the
included API endpoints, and create an authenticated app using
`New-UDManagedCalendarKit`. Finally, review the calendar's permissions.

The managed calendar saves events in SQLite and supports multiple calendars with
per-calendar permissions. If your app supplies and saves its own events instead,
see [supplying your own events](app-controlled-calendar.md).

## 1. Build and install the module

To build from source, you need Node.js and npm on your development machine.
From this repository's root, run:

```powershell
npm install --legacy-peer-deps
.\build.ps1
```

The deployable module is written to:

```text
output\PowerShellUniversal.Component.CalendarKit
```

Copy that **entire folder** into the `Modules` directory of your PSU repository.
For a default Windows installation, the result should look like this:

```text
C:\ProgramData\UniversalAutomation\Repository\Modules\
  PowerShellUniversal.Component.CalendarKit\
    PowerShellUniversal.Component.CalendarKit.psd1
    PowerShellUniversal.Component.CalendarKit.psm1
    index.<hash>.bundle.js
    public\
    private\
    .universal\
```

Keep the bundled JavaScript with the module. Copying only the PowerShell files
will not give PSU anything to render in the browser.

Node.js is needed to build the bundle, not to run the installed component.
The module requires PowerShell 7 or later on Windows and PowerShell 7.2 or later
on Linux. Raspberry Pi deployments require a 64-bit OS and ARM64 builds of
PowerShell and PowerShell Universal; confirm your PSU release supports that
architecture. Windows PowerShell 5.1, 32-bit Raspberry Pi OS, and macOS are not
supported.

## 2. Make SQLite available to PSU

The managed calendar requires the `sqlite3` command-line executable, version 3.24
or later, with SQLite JSON functions enabled for event PATCH requests. Install it
on the PSU server and put it on the **PSU service account's
PATH**. Having it available only in your own interactive terminal is not enough.
Restart the service after changing its environment.

By default, the database is created on first use at
`C:\ProgramData\CalendarKit\CalendarKit.db` on Windows or
`$HOME/CalendarKit/CalendarKit.db` on Linux. Importing the module creates and
secures the containing directory, but does not create the database. On Linux,
import and run PSU as the same account so that the account owns the directory
and database.

On Windows, CalendarKit discovers the Windows service named
`PowerShellUniversal` and grants its account, SYSTEM, and local Administrators
full access. If that service is absent, it uses the importing account instead.
Other ACL entries are removed from the directory and its existing database and
SQLite sidecar files. On Linux, the directory is restricted to mode `700` and
existing database files to `600`, for the PSU service account only. The private
directory also keeps newly created database files inaccessible to other users.

On either platform, the directory must be dedicated to this database, named
`CalendarKit`, and contain no other files or links; its parent must already
exist. Untrusted owners, links in the path, or insufficient permission to
secure the directory cause import to fail. Check backup access and ensure all
PSU processes that access the database use the expected account.

To use another location, set `UDCALENDAR_DATABASE_PATH` in every PSU process to
the same absolute file path in a dedicated `CalendarKit` directory. The `-Path`
overrides on individual data commands are not secured by module import;
administrators must manage their permissions separately.

## 3. Check that PSU has loaded the endpoints

PSU automatically loads the endpoint definitions from the installed module's
`.universal\endpoints.ps1`. You do not need to dot-source that file or add endpoint
definitions to your app.

After installing the module, check PSU's API list for the `/calendarkit` routes.
They require PSU authentication. If you previously added a manual dot-source line
to your repository's endpoint configuration, remove it to avoid duplicate routes.

## 4. Create an authenticated PSU app

Create an app in PSU with a base URL such as `/calendar`, enable authentication,
and use this as its app script:

> **For a shared calendar app: enable Authentication and allow an ordinary
> audience role as well as your calendar administrators in the app's Roles
> field.** The tested walkthrough uses `User`, `Administrator`, and `CalendarKit`,
> with both test accounts assigned `User`. Configure individual calendar grants
> separately. Allowing only `CalendarKit` and `Administrator` excludes ordinary
> viewers and editors. Do not rely on an empty Roles field: it denied app entry
> on the PSU 2026.3.3 instance used for the walkthrough.

```powershell
$moduleParameters = @{
    Name = 'PowerShellUniversal.Component.CalendarKit'
    ErrorAction = 'Stop'
}
Import-Module @moduleParameters

$appParameters = @{
    Title = 'Team Calendar'
    Content = {
        $calendarParameters = @{
            Id = 'team-calendar'
            DefaultView = 'week'
        }
        New-UDManagedCalendarKit @calendarParameters
    }
}
New-UDApp @appParameters
```

If you manage apps through repository configuration instead of the admin UI, a
matching entry in `.universal\dashboards.ps1` is:

```powershell
$appParameters = @{
    Name = 'Calendar'
    FilePath = 'dashboards\Calendar\Calendar.ps1'
    BaseUrl = '/calendar'
    Authenticated = $true
    Role = @('User', 'Administrator', 'CalendarKit')
    AutoDeploy = $true
}
New-PSUApp @appParameters
```

Save the app script at that `FilePath`, relative to your PSU repository. Choose
either the admin UI or repository configuration to create the app, not both.
Assign `User` to the ordinary viewers/editors in PSU, or substitute your own
audience role in both the identities and the app allowlist. If you use
`CalendarKitEnterprise`, include it in the app allowlist too.

Sign in and open the app. You should see a calendar named **Default**. Select a
date or time range, enter a title, and save. Reload the page to confirm the event
was stored.

The browser uses the signed-in user's same-origin credentials for API requests;
you do not put a token in the app script.

## 5. Set the calendar's permissions

**The Default calendar initially allows every signed-in user to view and edit.**
Change those grants before using it for a restricted schedule.

The module includes `.universal\roles.ps1`, which defines the `CalendarKit` role.
PSU loads it with the module configuration. Assign that role to the users who
should administer calendars; the module does not automatically grant membership.

Sign in with the PSU `Administrator`, `CalendarKit`, or `CalendarKitEnterprise`
role and open the gear icon in the calendar toolbar. From there you can create
calendars and change their names, colors, and access grants.

Choose an existing calendar from the settings drop-down and click **Manage
Selected**, or choose **New calendar**. Native PSU tabs separate General settings
from View, Edit, and Manage permissions. Placeholders explain user/role entry.
Switching tabs preserves unsaved input, and Save applies all tabs together.
Action buttons remain visible on smaller screens.

Continue with [using the managed calendar](managed-calendar.md) or follow the
[viewer/editor permissions walkthrough](calendar-permissions-walkthrough.md)
for a complete example with real PSU screenshots.
