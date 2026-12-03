# Troubleshooting

[Back to CalendarKit](../README.md) | [Setup](getting-started.md) | [Permissions](authentication-and-permissions.md) | [API reference](api-reference.md)

| Symptom | Check |
|---------|-------|
| The command is not recognized | Import the installed module in the app script and confirm PSU can find it. |
| The component is blank | Deploy the complete built module, including its JavaScript bundle. Check the browser console for loading errors. |
| API requests return 404 | Confirm the complete module is installed in PSU's repository Modules directory, including `.universal\endpoints.ps1`, and the routes appear in PSU. A resource-specific 404 can also mean the calendar or event does not exist. |
| API requests fail or redirect to login | Sign in to the authenticated app and check the API response. Being able to open an anonymous app does not grant API access. |
| A viewer or editor cannot open the app | Check the app's Security > Roles field and the identity's assigned roles. The tested shared app allows `User`, `Administrator`, and `CalendarKit`; ordinary viewers/editors have `User`. Do not assume empty Roles permits entry. Per-calendar grants do not bypass app entry restrictions. Sign out/in after changing identity roles. |
| A `CalendarKitEnterprise` user cannot open the app | An app restricted to `CalendarKit` and `Administrator` excludes users with only the enterprise role. Change the app's entry restriction; API administrator access does not bypass it. |
| A signed-in user gets 403 | Check their PSU identity, roles, and the calendar's grants. App access alone does not grant calendar access. |
| Events disappear after reload | With `New-UDCalendarKit`, implement persistence. With the managed component, inspect the save request and PSU logs. |
| SQLite errors | Check `sqlite3` on the service account's PATH, directory permissions, and the database path in each process. |
| Module import fails | Use PowerShell 7 or later on Windows or 7.2 or later on Linux. Check that the database directory is named `CalendarKit`, is dedicated to that database, and has no links in its path. On Windows, the importer must be able to change ACLs. On Linux, import and run PSU as the same account so it can secure the directory and database file modes. |
| Another user's changes are missing | Reload the app. There is no cross-browser live synchronization. |
