# Walkthrough: one calendar, a viewer, and an editor

This walkthrough creates a saved calendar where:

- `calviewer` can see events but cannot change them.
- `caleditor` can see, create, update, and delete events, but cannot change the
  calendar's permissions.
- A calendar administrator creates the calendar and controls its grants.

The calendar screenshots and permission checks were refreshed on December 1,
2026 in the real
[CalendarKit PSU app](https://psu.willywonka.dev/calendarkit/Home), running PSU
2026.3.3 with CalendarKit Pro 2.0. The deployed app is titled **Ohio PowerShell
Calendar**. No standalone frontend test app or simulated identities were used.
The PSU identity and app-security screenshots below are retained from the
original setup run.

The refreshed screenshots use CalendarKit's `calm` preset in dark mode.
`Theme` selects a visual preset, not light/dark mode: calendars follow PSU's
theme switch, including settings dialogs that are already open.

## Before starting

Complete the [installation and API setup](getting-started.md).
You need the managed component, SQLite, the module's automatically loaded
authenticated endpoints, and an administrator account.

> **There are two separate gates.** PSU decides who can open the app.
> CalendarKit decides which calendars they can view, edit, or manage.
> Passing one gate does not bypass the other.

Do not assign `Administrator`, `CalendarKit`, or `CalendarKitEnterprise` to
either test account. Any of those roles overrides individual calendar grants
and grants administration of every calendar.

## 1. Prepare the two ordinary PSU accounts

As your administrator, open **Secure > Identities** in PSU.

1. If needed, choose **Create Identity** and create a local account named
   `calviewer`. Select **User** in its **Role** field, enable **Local Account**,
   and set its password in PSU.
2. Repeat for `caleditor`, also assigning **User**.
3. If the identities already exist, open their properties and check the role
   assignments instead of recreating them.
4. Confirm neither identity has a calendar administration role, including any
   membership supplied by a policy or identity-provider claim.

Here, `User` is the ordinary PSU audience role. It is not a CalendarKit role and
does not grant access to this calendar by itself. If your installation uses a
different ordinary audience role, use that consistently instead.

![Both demo identities have the ordinary User role](images/calendar-demo-identities.png)

Sign out and back in after changing identity role assignments so testing uses a
fresh session.

## 2. Allow both accounts to open the app

In the admin console, open **Build > Apps > CalendarKit**, open the app properties
(the gear beside its name), and select **Security**.

Configure:

| App setting | Value |
|-------------|-------|
| Authentication | Enabled |
| Roles | `User`, `Administrator`, `CalendarKit` |

Save the app properties. Include `CalendarKitEnterprise` too if you have defined
and use that role.

![App authentication and explicit entry roles](images/calendar-app-security.png)

**These roles are an OR-based entry allowlist, not role assignments.** A user
needs any one listed role. Adding `CalendarKit` here does not give that role to
`calviewer` or `caleditor`; their `User` assignment lets them enter.

> **Do not leave app access implicit for this demo.** An empty app Roles field
> produced PSU's Unauthorized page on this instance, even after a fresh login
> and an app restart. The explicit allowlist above restored access. An app
> restricted to only `CalendarKit` and `Administrator` also excludes ordinary
> viewers and editors. This is separate from CalendarKit's API authorization.

For repository-managed app configuration, the equivalent is below. Use this
instead of creating a second app through the UI; adjust the script path for your
own repository.

```powershell
$appParameters = @{
    Name = 'CalendarKit'
    FilePath = 'dashboards\CalendarKit\CalendarKit.ps1'
    BaseUrl = '/calendarkit'
    Authenticated = $true
    Role = @('User', 'Administrator', 'CalendarKit')
    AutoDeploy = $true
}
New-PSUApp @appParameters
```

The app script uses the managed calendar, without `ReadOnly`:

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

Do not set `ReadOnly` for this shared app: that disables the editing UI for
everyone, including `caleditor`. The API's per-calendar grants should determine
who can edit.

## 3. Create a separate calendar as the administrator

Open the app while signed in as your calendar administrator.

1. Click the **Calendar settings** gear above the managed calendar.
2. Click **New calendar**.
3. Enter **User group permissions demo** as the name.
4. Choose a color. The screenshots use blue, `#1565C0`.
5. On **View** and **Edit**, leave the all-signed-in options unchecked.
   Click **Save**.
6. The settings selector remains open. Select **User group permissions demo**
   in the **Calendar** drop-down, and click **Manage Selected**.

The screenshot shows the settings list after creation; **New calendar** is the
same button used to add it.

![Calendar settings with the new calendar and New calendar button](images/calendar-settings-list.png)

Do not reuse **Default** for this exercise. Default initially grants all
authenticated users View and Edit; its actual grants may already have been
changed on an existing installation. This walkthrough does not change it or
other existing calendars. The separate **Demo** calendar visible in the
administrator screenshots is unrelated to this exercise.

## 4. Set the calendar's permissions

Select **User group permissions demo** and click **Manage Selected**. In the
**Manage calendar** dialog, configure exactly:

| Calendar setting | Value |
|------------------|-------|
| All signed-in users can view | Unchecked |
| All signed-in users can edit | Unchecked |
| View users | `calviewer` |
| View roles | Empty |
| Edit users | `caleditor` |
| Edit roles | Empty |
| Manage users | Empty |
| Manage roles | Empty |

Enter one identity or role per line. Use the actual signed-in PSU identity names;
for a domain identity, use the identity PSU supplies rather than assuming it is
the user's short name.

Use **General** for Name and Color, then the **View**, **Edit**, and **Manage**
tabs for their respective grants. Each permission tab contains native PSU
multiline textboxes for users and roles, with placeholder instructions and
examples. View and Edit each have their own all-signed-in checkbox.

![General tab for calendar name and color](images/calendar-settings-general.png)

![View tab granting calviewer read-only access](images/calendar-permissions.png)

![Edit tab granting caleditor event editing](images/calendar-settings-edit.png)

![Manage tab with no ordinary-user management grants](images/calendar-settings-manage.png)

Switch between tabs as needed; unsaved input is retained. Confirm the fields on
**Manage** are empty and click **Save** to apply **all tabs together**, not just
the selected tab. The action buttons remain visible at the bottom.

![Save applies grants from all permission tabs](images/calendar-permissions-save.png)

On narrow screens the fields stack into one column, so Save and Cancel stay
accessible.

![Narrow-screen settings with the action buttons visible](images/calendar-permissions-mobile.png)

Why this works:

- **Edit includes View**, so `caleditor` does not also need a View entry.
- **Manage includes Edit and View**. Neither ordinary account receives Manage.
- **Grants are additive.** Leaving `calviewer` out of Edit users will not make
  them read-only if they also match an Edit role or the all-signed-in Edit grant.
- The administrator still manages this calendar through their global
  calendar-administration role, even though the Manage fields are empty.
- `User` appears only in the PSU app entry allowlist, not in this calendar's
  View, Edit, or Manage role fields.

## 5. Add an initial event as the administrator

1. Close calendar settings.
2. Click CalendarKit's **Create** button in the sidebar. On a narrow screen,
   use the floating **Create Event** button.
3. In the quick-create card, choose **More options** to open the full native
   **New Event** editor.
4. Enter:
   - **Calendar:** `User group permissions demo`
   - **Add title:** `User group meeting - permissions walkthrough`
   - **All Day:** on
   - **Start:** December 1, 2026
   - **End:** December 1, 2026
5. Click **Create Event**.

Choose the calendar in the native event form, not in a separate toolbar.
The first editable calendar is used when none is selected. The sidebar
checkboxes only filter visibility; they do not choose where new events go.

The editor's end day is inclusive: this is a one-day event. The API stores its
exclusive end as December 2, 2026.

![Administrator has selected the demo calendar for the initial event](images/calendar-admin-event.png)

The managed component saves through its authenticated API to SQLite and reloads
the events. You do not need an `OnEventAdd` callback or a separate
`Save-UDCalendarEvent` call.

## 6. Verify calviewer is read-only

Use the app's account menu to **Sign Out**, then sign in as `calviewer` and open
the same app URL. Check the username in the upper-right corner.

1. Keep **User group permissions demo** checked under **Calendars** in the
   native sidebar. Use **Toggle sidebar** if it is collapsed.
2. Uncheck **Default** and any other unrelated calendars to keep this
   demonstration focused. This is a display filter, not a permission change.
3. Navigate to December 1, 2026 using the sidebar's month arrows and date
   buttons, then select **Agenda** in CalendarKit's view switcher.
4. Confirm the sample event is visible.
5. When no accessible calendar is writable, clicking the event does not open an
   editor, and the **Create** button is absent.
6. Select **Month** and an empty date. CalendarKit may navigate to that day's
   view, but it does not offer event creation when no calendar is writable.
7. Open **Calendar settings**: it reports **You cannot manage any calendars**.

![calviewer can read the sample event but has no writable calendar](images/calendar-viewer.png)

![The viewer cannot manage calendars](images/calendar-viewer-settings.png)

The gear remains visible; its presence does not mean the user has Manage access.
On the tested instance, neither accessible calendar was writable by `calviewer`.
Hiding a writable calendar does not revoke editing permission or disable
creation: only the actual grants determine whether the scheduler is read-only.

If another accessible calendar is writable, CalendarKit's native event UI can
also show edit/delete actions for a view-only event. The component rejects those
changes, and the API independently enforces permissions. Do not treat the
presence of an editor or a native success toast as proof that a write succeeded;
check the error message, reload the data, and verify API authorization.

### Server-side check performed on December 1, 2026

The real signed-in viewer session returned these API permissions for the demo:

```json
{
  "canEdit": false,
  "canManage": false
}
```

The calendar collection also returned `canCreate: false`. A same-origin `PUT`
of the existing demo event with its data unchanged returned **403**:

```json
{"error":"Access denied."}
```

This verifies an actual API authorization denial, not just hidden or disabled
controls. The test did not change the event.

## 7. Verify caleditor can save changes

Sign out, sign in as `caleditor`, and open the same app.

1. Confirm the username and keep the demo calendar visible in the sidebar.
2. Navigate to December 1, 2026 and select **Agenda**.
3. Click the sample event to open CalendarKit's event-details popover.
4. Click **Edit** to open **Edit Event**.
5. Change its title to `User group meeting - edited by caleditor`.
6. Click **Save Changes**, then reload the entire page.
7. Return to December 1 and **Agenda** and confirm the title survived the reload.

![caleditor can open the event editor and save a changed title](images/calendar-editor-edit.png)

Now verify creation:

1. Click **Create**, then **More options**.
2. Enter `Follow-up - created by caleditor` in **Add title**.
3. Select **User group permissions demo** in **Calendar**.
4. Turn **All Day** on and set both **Start** and **End** to December 2, 2026.
5. Click **Create Event**, reload the page, and return to December 1 and
   **Agenda** to see both events.

![caleditor adding a follow-up event](images/calendar-editor-add.png)

![The edited title remains after reload in caleditor's session](images/calendar-editor-saved.png)

Both events were verified after reload; the final viewer screenshot below shows
the complete two-event result.

Open **Calendar settings** again: `caleditor` still receives **You cannot manage
any calendars**. Editing events does not grant permission to change calendar
metadata or access grants, or to create additional calendars.

The API reported `canEdit: true`, `canManage: false`, and collection-level
`canCreate: false` for this session. `canCreate` refers to creating calendars,
not events; this user can create events in calendars where they have Edit.
Edit also permits deleting events; deletion and drag/resize were not exercised
in this walkthrough.

## 8. Recheck the viewer after the editor's changes

Sign out and back in as `calviewer`. Navigate to December 1, 2026 and select
**Agenda**.

Both the edited title and the new follow-up event should appear. Clicking the
edited event still does not open an editor when no accessible calendar is
writable. The final recheck confirmed `canEdit: false`, `canManage: false`, and
collection-level `canCreate: false`.

![calviewer sees the editor's persisted changes and remains read-only](images/calendar-viewer-final.png)

Existing open browser sessions need a reload to see another user's changes.
CalendarKit does not broadcast cross-browser live updates.

## Verified result

These checks were repeated on December 1, 2026 in the deployed CalendarKit Pro
app and its authenticated API, using real `calviewer` and `caleditor` sessions:

| Check on the demo calendar | calviewer | caleditor |
|---------------------------|-----------|-----------|
| Open the PSU app | Passed | Passed |
| Read the sample event | Passed | Passed |
| Open event editor | Unavailable with no writable calendar | Allowed through event popover |
| Update an event | API returned 403 | Saved and survived reload |
| Add an event | No Create control with no writable calendar | Saved and survived reload |
| Manage calendar grants | Not allowed | Not allowed |
| Create another calendar | API reports `canCreate: false` | API reports `canCreate: false` |
| See the editor's saved changes | Passed after signing back in | Passed after reload |

All calendar screenshots above show the refreshed CalendarKit UI, including
the native event editor, Agenda view, styled settings tabs, and narrow-screen
layout. The walkthrough calendar and its two sample events were left in place
for repeat testing. Default and the unrelated Demo calendar were not changed.

## Troubleshooting checkpoints

| Symptom | Check |
|---------|-------|
| PSU displays Unauthorized before the calendar loads | Check app Authentication, its Roles allowlist, and the identity's effective roles. Use an explicit ordinary audience role; calendar grants cannot fix app entry. |
| The API returns the correct calendar grants but the app is denied | These are separate authorization gates. This happened during the walkthrough; correcting app entry resolved it without changing calendar grants. |
| Need to recognize that app-entry error | See the actual [Unauthorized screen](images/calendar-app-unauthorized.png). |
| calviewer can edit the demo | Check all-signed-in Edit, Edit/Manage user and role grants, and the three global calendar-administration roles. A View entry is not a deny rule. |
| caleditor can view but cannot edit | Confirm the Edit user matches the signed-in identity, permissions were saved, and the app is not using `ReadOnly`. Reload after grant changes. |
| New event appears in the wrong calendar | Check **Calendar** in the event form; the first editable calendar is the fallback. Visibility checkboxes only control which calendars are displayed. |
| Default behaves differently | Its grants are independent. Unchecking it is not revoking access, and this walkthrough deliberately leaves its permissions unchanged. |
| Results do not match after changing PSU roles | Sign out and back in. Check policy/claim-based roles as well as explicit identity assignments. |

For the full model, see [authentication and permissions](authentication-and-permissions.md).
