param([string]$ModulePath)

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
if (-not $ModulePath) {
    $ModulePath = Join-Path $root 'PowerShellUniversal.Component.CalendarKit\PowerShellUniversal.Component.CalendarKit.psd1'
}
Import-Module $modulePath -Force
$PSDefaultParameterValues['Invoke-UDCalendarApi:Identity'] = 'tester'
$database = Join-Path ([System.IO.Path]::GetTempPath()) "calendarkit-test-$([guid]::NewGuid()).db"
$legacyDatabase = Join-Path ([System.IO.Path]::GetTempPath()) "calendarkit-legacy-$([guid]::NewGuid()).db"

function Assert-CalendarTest {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw $Message }
}

function New-PSUApiResponse {
    param($StatusCode, $ContentType, $Body)
    [pscustomobject]@{ StatusCode = $StatusCode; Body = $Body; ContentType = $ContentType }
}

try {
    $sqlite = (Get-Command sqlite3 -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
    'CREATE TABLE calendar_events (id TEXT PRIMARY KEY,title TEXT NOT NULL,start TEXT,end TEXT,allDay INTEGER NOT NULL DEFAULT 0,extendedProps TEXT); INSERT INTO calendar_events VALUES(''legacy'',''Legacy'',''2026-01-01'',NULL,1,''{}'');' | & $sqlite -batch -bail $legacyDatabase
    Assert-CalendarTest ($LASTEXITCODE -eq 0) 'Could not create legacy database.'
    $legacy = @(Get-UDCalendarEvent -Path $legacyDatabase -CalendarId default)
    Assert-CalendarTest ($legacy.Count -eq 1 -and $legacy[0].id -eq 'legacy') 'Legacy event was not retained in the default calendar.'
    Assert-CalendarTest ($legacy[0].version -cmatch '^[a-f0-9]{32}$') 'Legacy event did not receive a version.'
    $legacyAgain = @(Get-UDCalendarEvent -Path $legacyDatabase -CalendarId default)
    Assert-CalendarTest ($legacyAgain[0].version -ceq $legacy[0].version) 'Legacy version must remain stable across initialization.'
    $empty = Invoke-UDCalendarApi -Method GET -Path $database
    Assert-CalendarTest ($empty.StatusCode -eq 200 -and $empty.Body -eq '[]') 'Empty list must be a JSON array.'
    $anonymous = Invoke-UDCalendarApi -Method GET -Path $database -Identity ''
    Assert-CalendarTest ($anonymous.StatusCode -eq 403) 'An anonymous identity must not read events.'
    $json = '{"id":"test-id","title":"O\u0027Brien 🎵","start":"2026-11-30T12:15:33.123Z","end":"2026-11-30T13:15:33.123Z","allDay":false,"extendedProps":{"note":"a''b"}}'
    $created = Invoke-UDCalendarApi -Method POST -Path $database -Body $json
    Assert-CalendarTest ($created.StatusCode -eq 201) "Create failed: $($created.Body)"
    $read = @(Get-UDCalendarEvent -Path $database -Id 'test-id')
    Assert-CalendarTest ($read.Count -eq 1 -and $read[0].title -eq "O'Brien 🎵") 'Unicode or quoted title did not round-trip.'
    Assert-CalendarTest ($read[0].start -eq '2026-11-30T12:15:33.123Z') 'Timestamp did not round-trip.'
    Assert-CalendarTest ($read[0].extendedProps.note -eq "a'b") 'Extended properties did not round-trip.'
    $detailsJson = '{"id":"details","title":"Recurring","start":"2026-11-30T12:15:00Z","end":"2026-11-30T13:15:00Z","description":"Notes","location":"Here","guests":["a@example.com"],"reminders":[{"id":"r","type":"email","time":10}],"attachments":[{"id":"a","name":"Link","type":"link","url":"https://example.com"}],"recurrence":{"freq":"WEEKLY","until":"2027-01-01T00:00:00Z","exdates":["2026-12-07T12:15:00Z"]}}'
    $detailsCreated = Invoke-UDCalendarApi -Method POST -Path $database -Body $detailsJson
    Assert-CalendarTest ($detailsCreated.StatusCode -eq 201) "Details create failed: $($detailsCreated.Body)"
    $details = @(Get-UDCalendarEvent -Path $database -Id 'details')[0]
    Assert-CalendarTest ($details.description -eq 'Notes' -and $details.location -eq 'Here' -and $details.guests[0] -eq 'a@example.com') 'Event details did not round-trip.'
    Assert-CalendarTest ($details.recurrence.freq -eq 'WEEKLY' -and $details.recurrence.exdates.Count -eq 1 -and $details.reminders[0].id -eq 'r' -and $details.attachments[0].id -eq 'a') 'Recurrence or other details did not round-trip.'
    $initialVersion = $details.version
    Assert-CalendarTest ($initialVersion -cmatch '^[a-f0-9]{32}$') 'Event version missing or invalid.'
    $patchBody = @{
        version = $initialVersion
        title = 'Patched'
        description = $null
        guests = @('b@example.com')
        recurrence = @{ freq = 'MONTHLY' }
        extendedProps = @{ source = 'patch'; nested = @{ keep = 'yes'; remove = 'old' } }
    } | ConvertTo-Json -Depth 20 -Compress
    $patchParameters = @{ Method = 'PATCH'; Path = $database; Id = 'details'; Body = $patchBody }
    $patched = Invoke-UDCalendarApi @patchParameters
    Assert-CalendarTest ($patched.StatusCode -eq 200) "PATCH failed: $($patched.Body)"
    $details = @(Get-UDCalendarEvent -Path $database -Id 'details')[0]
    Assert-CalendarTest ($details.title -eq 'Patched' -and -not $details.PSObject.Properties['description'] -and $details.location -eq 'Here') 'PATCH must preserve omitted fields and remove null fields.'
    Assert-CalendarTest ($details.guests.Count -eq 1 -and $details.guests[0] -eq 'b@example.com' -and $details.recurrence.freq -eq 'MONTHLY' -and $details.recurrence.exdates.Count -eq 1) 'PATCH must replace arrays and merge nested objects.'
    Assert-CalendarTest ($details.version -cne $initialVersion) 'PATCH must change the event version.'
    $stale = Invoke-UDCalendarApi @patchParameters
    Assert-CalendarTest ($stale.StatusCode -eq 409) 'A stale PATCH must be rejected.'
    $nestedPatch = @{ version = $details.version; extendedProps = @{ nested = @{ remove = $null; added = 42 } } } | ConvertTo-Json -Depth 20 -Compress
    $patchParameters.Body = $nestedPatch
    $nested = Invoke-UDCalendarApi @patchParameters
    Assert-CalendarTest ($nested.StatusCode -eq 200) "Nested PATCH failed: $($nested.Body)"
    $details = @(Get-UDCalendarEvent -Path $database -Id 'details')[0]
    Assert-CalendarTest ($details.extendedProps.source -eq 'patch' -and $details.extendedProps.nested.keep -eq 'yes' -and $details.extendedProps.nested.added -eq 42 -and -not $details.extendedProps.nested.PSObject.Properties['remove']) 'Nested JSON merge semantics failed.'
    $beforeInvalid = $details.version
    foreach ($badBody in @(
        '{"title":"No version"}',
        (@{ version = $beforeInvalid; id = 'other' } | ConvertTo-Json -Compress),
        (@{ version = $beforeInvalid; title = $null } | ConvertTo-Json -Compress)
    )) {
        $patchParameters.Body = $badBody
        $bad = Invoke-UDCalendarApi @patchParameters
        Assert-CalendarTest ($bad.StatusCode -eq 400) 'Invalid PATCH must return 400.'
    }
    $details = @(Get-UDCalendarEvent -Path $database -Id 'details')[0]
    Assert-CalendarTest ($details.version -ceq $beforeInvalid -and $details.title -eq 'Patched') 'Invalid PATCH must not write.'
    $saveConflict = $false
    try {
        $saveParameters = @{ Path = $database; EventData = $details; Mode = 'Update'; ExpectedVersion = $initialVersion }
        $null = Save-UDCalendarEvent @saveParameters
    } catch [System.InvalidOperationException] {
        $saveConflict = $true
    }
    Assert-CalendarTest $saveConflict 'The transaction must reject a stale version even after a prior read.'
    $jobScript = {
        param($manifest, $databasePath, $version, $title)
        $ErrorActionPreference = 'Stop'
        Import-Module $manifest -Force
        function New-PSUApiResponse {
            param($StatusCode, $ContentType, $Body)
            [pscustomobject]@{ StatusCode = $StatusCode; Body = $Body; ContentType = $ContentType }
        }
        $body = @{ version = $version; title = $title } | ConvertTo-Json -Compress
        $parameters = @{ Method = 'PATCH'; Identity = 'tester'; Path = $databasePath; Id = 'details'; Body = $body }
        (Invoke-UDCalendarApi @parameters).StatusCode
    }
    $jobs = @(
        Start-Job -ScriptBlock $jobScript -ArgumentList $modulePath, $database, $beforeInvalid, 'Writer one'
        Start-Job -ScriptBlock $jobScript -ArgumentList $modulePath, $database, $beforeInvalid, 'Writer two'
    )
    try {
        $null = $jobs | Wait-Job
        if (@($jobs | Where-Object { $_.State -ne 'Completed' }).Count) {
            throw 'Concurrent PATCH test job failed.'
        }
        $statuses = @($jobs | Receive-Job | Sort-Object)
        Assert-CalendarTest ($statuses.Count -eq 2 -and $statuses[0] -eq 200 -and $statuses[1] -eq 409) 'Concurrent PATCH writers must have exactly one winner.'
    } finally {
        $jobs | Remove-Job -Force
    }
    $details = @(Get-UDCalendarEvent -Path $database -Id 'details')[0]
    $beforeInvalid = $details.version
    $detailsUpdated = Invoke-UDCalendarApi -Method PUT -Path $database -Id 'details' -Body '{"title":"Replaced","start":"2026-11-30T12:15:00Z","description":"Updated"}'
    Assert-CalendarTest ($detailsUpdated.StatusCode -eq 200) 'Event details update failed.'
    $details = @(Get-UDCalendarEvent -Path $database -Id 'details')[0]
    Assert-CalendarTest ($details.description -eq 'Updated' -and -not $details.PSObject.Properties['recurrence']) 'Replacing an event must replace its stored details.'
    Assert-CalendarTest ($details.version -cne $beforeInvalid) 'PUT must change the event version.'
    $detailsDeleted = Invoke-UDCalendarApi -Method DELETE -Path $database -Id 'details'
    Assert-CalendarTest ($detailsDeleted.StatusCode -eq 204) 'Details event delete failed.'
    $recreated = Invoke-UDCalendarApi -Method POST -Path $database -Body $detailsJson
    Assert-CalendarTest ($recreated.StatusCode -eq 201) 'Deleted event ID should be reusable.'
    $patchParameters.Body = @{ version = $details.version; title = 'Stale after recreation' } | ConvertTo-Json -Compress
    $recreatedConflict = Invoke-UDCalendarApi @patchParameters
    Assert-CalendarTest ($recreatedConflict.StatusCode -eq 409) 'A deleted event version must not authorize changes after recreation.'
    $detailsDeleted = Invoke-UDCalendarApi -Method DELETE -Path $database -Id 'details'
    Assert-CalendarTest ($detailsDeleted.StatusCode -eq 204) 'Recreated details event delete failed.'
    $duplicate = Invoke-UDCalendarApi -Method POST -Path $database -Body $json
    Assert-CalendarTest ($duplicate.StatusCode -eq 409) 'Duplicate create should return 409.'
    $invalid = Invoke-UDCalendarApi -Method POST -Path $database -Body '{"title":"","start":"2026-01-01"}'
    Assert-CalendarTest ($invalid.StatusCode -eq 400) 'Invalid event should return 400.'
    $updated = Invoke-UDCalendarApi -Method PUT -Path $database -Id 'test-id' -Body '{"title":"Updated","start":"2026-12-01","end":"2026-12-02","allDay":true}'
    Assert-CalendarTest ($updated.StatusCode -eq 200) "Update failed: $($updated.Body)"
    $allDay = @(Get-UDCalendarEvent -Path $database -Id 'test-id')[0]
    Assert-CalendarTest ($allDay.start -eq '2026-12-01' -and $allDay.end -eq '2026-12-02' -and $allDay.allDay) 'All-day dates did not round-trip.'
    $missing = Invoke-UDCalendarApi -Method PUT -Path $database -Id 'missing' -Body '{"title":"Missing","start":"2026-01-01"}'
    Assert-CalendarTest ($missing.StatusCode -eq 404) 'Missing update should return 404.'
    $mismatch = Invoke-UDCalendarApi -Method PUT -Path $database -Id 'test-id' -Body '{"id":"other","title":"Bad","start":"2026-01-01"}'
    Assert-CalendarTest ($mismatch.StatusCode -eq 400) 'Mismatched ID should return 400.'
    $deleted = Invoke-UDCalendarApi -Method DELETE -Path $database -Id 'test-id'
    Assert-CalendarTest ($deleted.StatusCode -eq 204) 'Delete should return 204.'
    $notFound = Invoke-UDCalendarApi -Method GET -Path $database -Id 'test-id'
    Assert-CalendarTest ($notFound.StatusCode -eq 404) 'Missing event should return 404.'
    Assert-CalendarTest (@(Get-UDCalendarEvent -Path $database).Count -eq 0) 'Deleted event remains in database.'
    $calendarBody = '{"id":"private","name":"Private","color":"#abcdef","ViewUsers":["viewer"],"EditRoles":["editors"],"ManageUsers":["manager"]}'
    $createdCalendar = Invoke-UDCalendarManagementApi -Method POST -Identity admin -Roles Administrator -Path $database -Body $calendarBody
    Assert-CalendarTest ($createdCalendar.StatusCode -eq 201) "Calendar creation failed: $($createdCalendar.Body)"
    $enterpriseParameters = @{
        Identity = 'enterprise-manager'
        Roles = @('CalendarKitEnterprise')
        Path = $database
        Method = 'GET'
    }
    $enterpriseListing = Invoke-UDCalendarManagementApi @enterpriseParameters
    $enterpriseData = $enterpriseListing.Body | ConvertFrom-Json
    if ($enterpriseListing.StatusCode -ne 200 -or -not $enterpriseData.canCreate -or
        -not @($enterpriseData.calendars | Where-Object { $_.id -eq 'private' -and $_.canManage -and $_.canEdit }).Count) {
        throw 'Enterprise managers must see and manage private calendars and be able to create calendars.'
    }
    $enterpriseParameters.Method = 'POST'
    $enterpriseParameters.Body = '{"id":"enterprise","name":"Enterprise","color":"#123456"}'
    $enterpriseCreate = Invoke-UDCalendarManagementApi @enterpriseParameters
    if ($enterpriseCreate.StatusCode -ne 201) {
        throw "Enterprise calendar creation failed: $($enterpriseCreate.Body)"
    }
    $enterpriseParameters.Method = 'PUT'
    $enterpriseParameters.Id = 'enterprise'
    $enterpriseParameters.Body = '{"name":"Enterprise updated","color":"#654321"}'
    $enterpriseUpdate = Invoke-UDCalendarManagementApi @enterpriseParameters
    if ($enterpriseUpdate.StatusCode -ne 200) {
        throw "Enterprise calendar update failed: $($enterpriseUpdate.Body)"
    }
    $enterpriseParameters.Method = 'DELETE'
    $enterpriseParameters.Remove('Body')
    $enterpriseDelete = Invoke-UDCalendarManagementApi @enterpriseParameters
    if ($enterpriseDelete.StatusCode -ne 204) {
        throw "Enterprise calendar deletion failed: $($enterpriseDelete.Body)"
    }
    $hidden = Invoke-UDCalendarManagementApi -Method GET -Identity stranger -Path $database
    $hiddenData = $hidden.Body | ConvertFrom-Json
    Assert-CalendarTest (@($hiddenData.calendars | Where-Object id -eq private).Count -eq 0) 'Private calendar leaked in listing.'
    $readOnly = Invoke-UDCalendarApi -Method GET -Identity viewer -Path $database -CalendarId private
    Assert-CalendarTest ($readOnly.StatusCode -eq 200) 'Viewer cannot read private calendar.'
    $denied = Invoke-UDCalendarApi -Method POST -Identity viewer -Path $database -CalendarId private -Body $json
    Assert-CalendarTest ($denied.StatusCode -eq 403) 'Viewer can write private calendar.'
    $createdPrivate = Invoke-UDCalendarApi -Method POST -Identity editor -Roles editors -Path $database -CalendarId private -Body $json
    Assert-CalendarTest ($createdPrivate.StatusCode -eq 201) "Editor could not create event: $($createdPrivate.Body)"
    $privateVersion = ($createdPrivate.Body | ConvertFrom-Json).version
    $privatePatch = @{ version = $privateVersion; title = 'Authorized patch' } | ConvertTo-Json -Compress
    $privateParameters = @{ Method = 'PATCH'; Identity = 'viewer'; Path = $database; CalendarId = 'private'; Id = 'test-id'; Body = $privatePatch }
    $viewerPatch = Invoke-UDCalendarApi @privateParameters
    Assert-CalendarTest ($viewerPatch.StatusCode -eq 403) 'Viewer must not patch a private event.'
    $privateParameters.Identity = 'tester'
    $privateParameters.CalendarId = 'default'
    $wrongPatch = Invoke-UDCalendarApi @privateParameters
    Assert-CalendarTest ($wrongPatch.StatusCode -eq 404) 'Cross-calendar PATCH must not find the event.'
    $privateParameters.Identity = 'editor'
    $privateParameters.CalendarId = 'private'
    $privateParameters.Roles = @('editors')
    $editorPatch = Invoke-UDCalendarApi @privateParameters
    Assert-CalendarTest ($editorPatch.StatusCode -eq 200) 'Editor must be able to patch a private event.'
    $wrongCalendar = Invoke-UDCalendarApi -Method GET -Identity tester -Path $database -Id test-id
    Assert-CalendarTest ($wrongCalendar.StatusCode -eq 404) 'Event leaked into default calendar.'
    $collision = Invoke-UDCalendarApi -Method POST -Identity tester -Path $database -Body $json
    Assert-CalendarTest ($collision.StatusCode -eq 409) 'Cross-calendar ID collision was not rejected.'
    $wrongUpdate = Invoke-UDCalendarApi -Method PUT -Identity tester -Path $database -Id test-id -Body '{"title":"Wrong","start":"2026-01-01"}'
    Assert-CalendarTest ($wrongUpdate.StatusCode -eq 404) 'Cross-calendar update was not rejected.'
    $wrongDelete = Invoke-UDCalendarApi -Method DELETE -Identity tester -Path $database -Id test-id
    Assert-CalendarTest ($wrongDelete.StatusCode -eq 404) 'Cross-calendar delete was not rejected.'
    $snapshotParameters = @{ Path = $database; Id = 'private' }
    $snapshot = @(Get-UDCalendar @snapshotParameters)[0]._accessJson
    $revoke = Invoke-UDCalendarManagementApi -Method PUT -Identity manager -Path $database -Id private -Body '{"name":"Private","color":"#abcdef","EditRoles":["editors"],"ManageUsers":["manager"]}'
    Assert-CalendarTest ($revoke.StatusCode -eq 200) "Manager could not update grants: $($revoke.Body)"
    $revoked = Invoke-UDCalendarApi -Method GET -Identity viewer -Path $database -CalendarId private
    Assert-CalendarTest ($revoked.StatusCode -eq 403) 'Revoked viewer still has access.'
    foreach ($operation in @(
        { Get-UDCalendarEvent -Path $database -CalendarId private -ExpectedAccessJson $snapshot },
        { Save-UDCalendarEvent -Path $database -CalendarId private -EventData @{ id='test-id'; title='Denied'; start='2026-01-01' } -Mode Update -ExpectedAccessJson $snapshot },
        { Remove-UDCalendarEvent -Path $database -CalendarId private -Id test-id -ExpectedAccessJson $snapshot },
        { Save-UDCalendar -Path $database -Mode Update -Calendar @{ id='private'; name='Denied'; color='#abcdef' } -ExpectedAccessJson $snapshot },
        { Remove-UDCalendar -Path $database -Id private -ExpectedAccessJson $snapshot }
    )) {
        $blocked = $false
        try { & $operation | Out-Null } catch [System.UnauthorizedAccessException] { $blocked = $true }
        Assert-CalendarTest $blocked 'Stale access snapshot was not rejected atomically.'
    }
    $nonempty = Invoke-UDCalendarManagementApi -Method DELETE -Identity manager -Path $database -Id private
    Assert-CalendarTest ($nonempty.StatusCode -eq 409) 'Nonempty calendar was deleted.'
    $deletePrivate = Invoke-UDCalendarApi -Method DELETE -Identity editor -Roles editors -Path $database -CalendarId private -Id test-id
    Assert-CalendarTest ($deletePrivate.StatusCode -eq 204) 'Editor could not delete private event.'
    $deleteCalendar = Invoke-UDCalendarManagementApi -Method DELETE -Identity manager -Path $database -Id private
    Assert-CalendarTest ($deleteCalendar.StatusCode -eq 204) 'Manager could not delete empty calendar.'
    Write-Host 'Calendar data and API tests passed.'
} finally {
    Remove-Item -LiteralPath $database -ErrorAction SilentlyContinue
    Remove-Item -LiteralPath $legacyDatabase -ErrorAction SilentlyContinue
}
