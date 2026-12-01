# API reference

[Back to CalendarKit](../README.md) | [Setup](getting-started.md#3-check-that-psu-has-loaded-the-endpoints) | [Permissions](authentication-and-permissions.md)

All routes below require PSU authentication and enforce CalendarKit permissions.
The browser uses the signed-in user's same-origin credentials for API requests;
you do not put a token in the app script.

| Method | Route | Operation |
|--------|-------|-----------|
| GET | `/calendarkit/calendars` | List accessible calendars and whether the caller can create one. |
| POST | `/calendarkit/calendars` | Create a calendar. |
| GET, PUT, DELETE | `/calendarkit/calendars/:calendarId` | Read, replace, or delete calendar metadata. |
| GET, POST | `/calendarkit/calendars/:calendarId/events` | List or create events. |
| GET, PUT, PATCH, DELETE | `/calendarkit/calendars/:calendarId/events/:id` | Read, replace, partially update, or delete an event. |

The shorter `/calendarkit/events` and `/calendarkit/events/:id` routes operate on
the Default calendar with the same event methods and permissions.

## Authenticate an automation client

Install the module and load its [API endpoints](getting-started.md) in PSU first.
No browser app or CalendarKit module installation is required on the client.
Use your PSU server's HTTPS origin followed by the routes above, not an
`/admin` URL or an app's `/Home` URL.

In PSU, open **Secure > Application Tokens** and create an app token for the
identity used by your integration, with the appropriate roles and an expiration.
See [PSU app tokens](https://docs.devolutions.net/powershell-universal/security/app-tokens/).
Send the token as `Authorization: Bearer <token>` on every request.
Create the token under Application Tokens, not PSU's Secret Variables. If
enhanced app token security is enabled, save the token securely when it is
created; PSU cannot show it again afterward.

- Use a dedicated automation identity and the least-privileged token roles.
  Grant that identity or one of its token roles View, Edit, or Manage on the
  target calendar. A token does not bypass calendar permissions.
- View reads events; Edit creates, replaces, and deletes events; Manage changes
  calendar metadata and grants and includes Edit and View.
- Creating calendars requires the `Administrator`, `CalendarKit`, or
  `CalendarKitEnterprise` role. These grant access to **all** calendars, so do
  not use them merely to let an integration write events to one calendar.
- PSU supplies the authenticated identity and roles. Do not send `Identity` or
  `Roles` in the JSON body to try to authorize a request. App entry-role settings
  do not authorize or restrict these separate API routes.

Set `PSU_APP_TOKEN` in the environment of the client running these examples,
using the app token value without the `Bearer` prefix. For CI, provide that
environment variable from your CI secret store. Never commit the token, paste
it into examples, or disable TLS verification. The examples assume the
environment variable is already set.

## PowerShell: Invoke-RestMethod

Run these blocks in order. The event example defaults to the existing `default`
calendar; replace its ID with a calendar the automation identity can edit.
It creates and later deletes only its own sample event.

### Connect and discover calendars

```powershell
$ErrorActionPreference = 'Stop'
$baseUri = 'https://psu.example.com' # Replace with your server's origin.
if ([string]::IsNullOrWhiteSpace($env:PSU_APP_TOKEN)) {
    throw 'Create an app token in PSU under Secure > Application Tokens, then set PSU_APP_TOKEN in your client environment.'
}
$request = @{
    Headers = @{
        Authorization = "Bearer $env:PSU_APP_TOKEN"
        Accept = 'application/json'
    }
    ErrorAction = 'Stop'
}

$catalog = Invoke-RestMethod @request -Uri "$baseUri/calendarkit/calendars"
$catalog.calendars | Select-Object id, name, canEdit, canManage
$catalog.canCreate # Permission to create calendars, not events.

$calendarId = 'default'
$calendarUri = "$baseUri/calendarkit/calendars/$([uri]::EscapeDataString($calendarId))"
$eventsUri = "$calendarUri/events"
$events = Invoke-RestMethod @request -Uri $eventsUri
$events | Select-Object id, title, start, end, allDay
```

The calendar collection is an object containing `calendars` and `canCreate`.
The event collection is a JSON array, including `[]` when empty. Only managers
receive the calendar's grant fields in calendar GET responses.

### Create, patch, and delete an event

```powershell
$body = @{
    title = 'API integration example'
    start = '2026-12-10T18:00:00Z'
    end = '2026-12-10T19:00:00Z'
    allDay = $false
    description = 'Created programmatically'
    location = 'Online'
    extendedProps = @{ source = 'automation' }
} | ConvertTo-Json -Depth 20

$createRequest = @{
    Uri = $eventsUri
    Method = 'Post'
    ContentType = 'application/json; charset=utf-8'
    Body = $body
}
$created = Invoke-RestMethod @request @createRequest
$eventUri = "$eventsUri/$([uri]::EscapeDataString($created.id))"

# Read the current event and send its version with only the fields to change.
$event = Invoke-RestMethod @request -Uri $eventUri
$patchBody = @{
    version = $event.version
    title = 'API integration example - updated'
} | ConvertTo-Json -Depth 20
$patchRequest = @{
    Uri = $eventUri
    Method = 'Patch'
    ContentType = 'application/json; charset=utf-8'
    Body = $patchBody
}
$updated = Invoke-RestMethod @request @patchRequest

# Read it back independently to verify persistence.
$saved = Invoke-RestMethod @request -Uri $eventUri
if ($saved.title -ne $updated.title) { throw 'The event update was not persisted.' }
$saved

# Cleanup: delete only the event created above. A successful DELETE has no body.
Invoke-RestMethod @request -Uri $eventUri -Method Delete
```

### Create a calendar and manage grants

This optional block requires a calendar-administrator token. It creates a new,
empty calendar, reads its full grant configuration, renames it without dropping
grants, and deletes it. Replace the example user names with actual PSU identities.
For routine event automation, configure grants once as an administrator and use
a separate, restricted token afterward.

```powershell
$calendarBody = @{
    name = 'API integration sandbox'
    color = '#1565c0'
    AllAuthenticatedView = $false
    AllAuthenticatedEdit = $false
    ViewUsers = @('calviewer')
    ViewRoles = @()
    EditUsers = @('caleditor')
    EditRoles = @()
    ManageUsers = @()
    ManageRoles = @()
} | ConvertTo-Json -Depth 20

$createCalendarRequest = @{
    Uri = "$baseUri/calendarkit/calendars"
    Method = 'Post'
    ContentType = 'application/json; charset=utf-8'
    Body = $calendarBody
}
$newCalendar = Invoke-RestMethod @request @createCalendarRequest
$newCalendarUri = "$baseUri/calendarkit/calendars/$([uri]::EscapeDataString($newCalendar.id))"
$calendar = Invoke-RestMethod @request -Uri $newCalendarUri
$calendar.name = 'API integration sandbox - renamed'
# Modify ViewUsers/EditRoles/etc. here if changing grants. PUT sends all grants.
$replaceCalendarRequest = @{
    Uri = $newCalendarUri
    Method = 'Put'
    ContentType = 'application/json; charset=utf-8'
    Body = ($calendar | ConvertTo-Json -Depth 20)
}
$renamed = Invoke-RestMethod @request @replaceCalendarRequest
$renamed

# Only empty, non-Default calendars can be deleted.
Invoke-RestMethod @request -Uri $newCalendarUri -Method Delete
```

## curl: shell integration

These examples use **Bash**, curl **7.76 or later** (`--fail-with-body`), and
**jq** to read JSON and generate replacement payloads. Run in Bash, WSL, or a
Linux/macOS shell, not as PowerShell syntax. On Windows PowerShell, use the
`Invoke-RestMethod` examples above; `curl` may be an alias rather than curl.

Run in a new working directory: the examples write the named JSON files there.
Those files can contain event data and grants; protect and remove them when done.
No token is written to these files. `--fail-with-body` reports HTTP errors with
a nonzero exit code while retaining the server's error response.

### Discover calendars and manage a sample event

```bash
set -euo pipefail
: "${PSU_APP_TOKEN:?Create an app token in PSU under Secure > Application Tokens, then set PSU_APP_TOKEN in your client environment}"
base_url='https://psu.example.com'
calendar_id='default' # Replace with an existing calendar you can edit.
calendar_uri="$base_url/calendarkit/calendars/$(printf '%s' "$calendar_id" | jq -sRr @uri)"
events_uri="$calendar_uri/events"

curl --silent --show-error --fail-with-body \
  -H "Authorization: Bearer $PSU_APP_TOKEN" \
  "$base_url/calendarkit/calendars" |
  jq '{canCreate, calendars}'

curl --silent --show-error --fail-with-body \
  -H "Authorization: Bearer $PSU_APP_TOKEN" "$events_uri" | jq .

cat > event-create.json <<'JSON'
{
  "title": "curl integration example",
  "start": "2026-12-10T18:00:00Z",
  "end": "2026-12-10T19:00:00Z",
  "allDay": false,
  "description": "Created programmatically",
  "extendedProps": {"source": "curl"}
}
JSON

curl --silent --show-error --fail-with-body \
  -H "Authorization: Bearer $PSU_APP_TOKEN" -H 'Content-Type: application/json' \
  --data-binary @event-create.json "$events_uri" > event-created.json
event_id=$(jq -er '.id | select(type == "string" and length > 0)' event-created.json)
event_uri="$events_uri/$(printf '%s' "$event_id" | jq -sRr @uri)"

curl --silent --show-error --fail-with-body \
  -H "Authorization: Bearer $PSU_APP_TOKEN" "$event_uri" > event-current.json
jq '.title = "curl integration example - updated"' event-current.json > event-update.json
curl --silent --show-error --fail-with-body --request PUT \
  -H "Authorization: Bearer $PSU_APP_TOKEN" -H 'Content-Type: application/json' \
  --data-binary @event-update.json "$event_uri" | jq .

# Verify the persisted title in a separate request.
curl --silent --show-error --fail-with-body \
  -H "Authorization: Bearer $PSU_APP_TOKEN" "$event_uri" |
  jq -e '.title == "curl integration example - updated"'

# Delete only this example's event; expect HTTP 204 and no response body.
curl --silent --show-error --fail-with-body --request DELETE \
  -H "Authorization: Bearer $PSU_APP_TOKEN" \
  --write-out 'HTTP %{http_code}\n' "$event_uri"
```

### Calendar administration with curl

Use a calendar-administrator token for this optional example. It creates and
deletes a separate empty sandbox calendar, not the calendar selected above.

```bash
cat > calendar-create.json <<'JSON'
{
  "name": "curl integration sandbox",
  "color": "#1565c0",
  "AllAuthenticatedView": false,
  "AllAuthenticatedEdit": false,
  "ViewUsers": ["calviewer"],
  "ViewRoles": [],
  "EditUsers": ["caleditor"],
  "EditRoles": [],
  "ManageUsers": [],
  "ManageRoles": []
}
JSON

curl --silent --show-error --fail-with-body \
  -H "Authorization: Bearer $PSU_APP_TOKEN" -H 'Content-Type: application/json' \
  --data-binary @calendar-create.json "$base_url/calendarkit/calendars" > calendar-created.json
new_calendar_id=$(jq -er '.id | select(type == "string" and length > 0)' calendar-created.json)
new_calendar_uri="$base_url/calendarkit/calendars/$(printf '%s' "$new_calendar_id" | jq -sRr @uri)"

curl --silent --show-error --fail-with-body \
  -H "Authorization: Bearer $PSU_APP_TOKEN" "$new_calendar_uri" > calendar-current.json
# Retain all grant fields when replacing metadata; edit the grant arrays as needed.
jq '.name = "curl integration sandbox - renamed"' calendar-current.json > calendar-update.json
curl --silent --show-error --fail-with-body --request PUT \
  -H "Authorization: Bearer $PSU_APP_TOKEN" -H 'Content-Type: application/json' \
  --data-binary @calendar-update.json "$new_calendar_uri" | jq .

curl --silent --show-error --fail-with-body --request DELETE \
  -H "Authorization: Bearer $PSU_APP_TOKEN" \
  --write-out 'HTTP %{http_code}\n' "$new_calendar_uri"
```

## Request bodies

POST accepts a JSON object and generates an ID if omitted. PUT replaces the
resource; an ID in its body must match the route. Calendar bodies contain `name`,
a six-digit hex `color`, and the grant fields: `AllAuthenticatedView`,
`AllAuthenticatedEdit`, `ViewUsers`, `ViewRoles`, `EditUsers`, `EditRoles`,
`ManageUsers`, and `ManageRoles`. The first two are booleans; the rest are arrays.
Omitted grants are cleared on replacement.

See [stored data and dates](stored-data.md) for event fields and date formats.
Timed events should include `Z` or an explicit UTC offset when time-zone
interpretation matters. All-day events use date-only strings and an
**exclusive end**: December 10 only is `start: "2026-12-10"`,
`end: "2026-12-11"`, `allDay: true`.

Event PUT also replaces the entire event, including description, recurrence,
guests, reminders, attachments, and extended properties; omitted details are
removed. PUT remains unconditional: coordinate concurrent writers to avoid
overwriting someone else's changes.

Event GET and write responses include an opaque `version` string. PATCH requires
that exact version in its JSON object and returns 409 if the event has changed.
Read the latest event, review the conflicting changes, and retry with its new
version. PUT and other server-side event saves also change the version; existing
events receive one during database initialization. DELETE is unconditional.

PATCH uses JSON Merge Patch semantics for supported event fields: omitted fields
remain unchanged, `null` removes an optional field, nested objects merge recursively,
and arrays replace the entire array. Removing required `title` or `start` fails
validation. Removing `end` clears it; removing `allDay` resets it to false, and
removing `extendedProps` resets it to an empty object. Only an object is accepted
at the root; `version` is required and `id` and unknown fields are rejected.
The same Edit permission is required for PUT and PATCH. The version is in the
body, not an ETag or `If-Match` header. The managed calendar uses PATCH and
reloads the stored event after a conflict.

Event IDs are globally
unique across calendars; duplicate POST IDs return 409. Do not blindly retry
POST after a network timeout: check whether the resource was created first.
An event PUT cannot move an event to a different calendar.
All writers must use the upgraded module for version checks to detect their
changes; older module versions and direct SQLite writes do not maintain versions.

Guest and reminder fields are stored data only; the module does not send
invitations or notifications. Writes do not push updates into other open
calendar browsers; reload those clients to see external changes.

## Responses

Successful requests return 200, creation returns 201, and deletion returns 204.
Invalid input returns 400, denied access 403, missing resources 404, and conflicts
409. Unexpected failures return 500 and are logged in PSU.

Errors produced by CalendarKit have a JSON body such as
`{"error":"Access denied."}`. PSU or a reverse proxy may reject the request
before the handler runs and return a different body.

| Result | What to check |
|--------|---------------|
| 401, a login redirect, or HTML instead of JSON | Token missing, expired, revoked, or not accepted by PSU; verify the origin and route too. Do not follow a login redirect as though it were API success. |
| 403 | The token identity/roles lack the required calendar grant or global calendar-creation role. Check the same token's calendar listing. |
| 400 | Validate JSON types, required title/start or name/color, date values, and matching route/body IDs. |
| 404 | Verify the calendar/event ID and route. |
| 409 | Duplicate ID, stale event version on PATCH, or attempting to delete a nonempty calendar. |
| 500 | Consult PSU logs; do not treat it as an empty collection or successful write. |

`Invoke-RestMethod` throws on HTTP errors; use `try`/`catch` in automation to log
the status and response without logging authorization headers. curl's flags
above fail on HTTP errors; handle its nonzero exit code in your integration.
Never use an administrator token to work around an unexplained 403.
