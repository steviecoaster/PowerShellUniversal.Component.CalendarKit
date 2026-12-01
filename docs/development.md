# Development and command help

[Back to CalendarKit](../README.md) | [Installation](getting-started.md#1-build-and-install-the-module) | [Command reference](command-reference.md)

## Source and build layout

React sources live in [Components](../Components). PowerShell sources and endpoint
definitions live in [PowerShellUniversal.Component.CalendarKit](../PowerShellUniversal.Component.CalendarKit).
The frontend uses `calendarkit-pro`; its components are registered in
`Components/index.js`.
Generated assets go to `dist`; [build.ps1](../build.ps1) stages the deployable module
under `output`. `npm run dev` watches JavaScript changes but does not deploy them
to your installed PSU module.

## Command help

Every module function has comment-based help:

```powershell
$helpParameters = @{ Name = 'New-UDManagedCalendarKit'; Full = $true }
Get-Help @helpParameters
$exampleParameters = @{ Name = 'Save-UDCalendarEvent'; Examples = $true }
Get-Help @exampleParameters
```

The comment-help test checks parameter documentation and parses examples for
all functions, then checks rendered help for exported commands in both the source
and built modules.

## Tests

After building, run:

```powershell
npm test
.\Tests\Test-CommentHelp.ps1
.\Tests\Test-DatabaseSecurity.ps1
.\Tests\Test-FunctionStyle.ps1
.\Tests\Test-ModuleImport.ps1
.\Tests\Test-ModuleConfiguration.ps1
.\Tests\Test-CalendarAccess.ps1
.\Tests\Test-CalendarData.ps1
```

Data tests require `sqlite3` and use temporary databases.
