$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$moduleName = 'PowerShellUniversal.Component.CalendarKit'
$originalPath = $env:UDCALENDAR_DATABASE_PATH
$testRoot = Join-Path ([System.IO.Path]::GetTempPath()) "calendarkit-security-$([guid]::NewGuid())"
$directory = Join-Path $testRoot 'CalendarKit'
$database = Join-Path $directory 'test.db'
$extra = Join-Path $directory 'unrelated.txt'
$null = New-Item -Path $testRoot -ItemType Directory
$env:UDCALENDAR_DATABASE_PATH = $database

try {
    if (-not $IsWindows) {
        $manifest = Join-Path $root "$moduleName\$moduleName.psd1"
        Import-Module $manifest -Force -ErrorAction Stop
        $directoryMode = [System.IO.File]::GetUnixFileMode($directory)
        $expectedDirectoryMode = [System.IO.UnixFileMode]::UserRead -bor
            [System.IO.UnixFileMode]::UserWrite -bor
            [System.IO.UnixFileMode]::UserExecute
        if ($directoryMode -ne $expectedDirectoryMode) {
            throw "The database directory must be private to the PSU user; found mode $directoryMode."
        }

        [System.IO.File]::WriteAllText($database, 'test')
        [System.IO.File]::SetUnixFileMode(
            $database,
            [System.IO.UnixFileMode]::UserRead -bor
                [System.IO.UnixFileMode]::UserWrite -bor
                [System.IO.UnixFileMode]::GroupRead -bor
                [System.IO.UnixFileMode]::OtherRead
        )
        Import-Module $manifest -Force -ErrorAction Stop
        $fileMode = [System.IO.File]::GetUnixFileMode($database)
        $expectedFileMode = [System.IO.UnixFileMode]::UserRead -bor [System.IO.UnixFileMode]::UserWrite
        if ($fileMode -ne $expectedFileMode) {
            throw "The database file must be private to the PSU user; found mode $fileMode."
        }

        [System.IO.File]::WriteAllText($extra, 'keep')
        $rejected = $false
        try {
            Import-Module $manifest -Force -ErrorAction Stop
        } catch {
            if ($_.Exception.Message -notmatch 'unrelated file or link') {
                throw
            }
            $rejected = $true
        }
        if (-not $rejected -or -not (Test-Path -LiteralPath $extra)) {
            throw 'Import must reject unrelated files without deleting them.'
        }
        Remove-Module $moduleName -Force -ErrorAction SilentlyContinue
        Write-Host "Unix database directory security verified: $manifest"
        return
    }

    foreach ($moduleDirectory in @((Join-Path $root $moduleName), (Join-Path $root "output\$moduleName"))) {
        $manifest = Join-Path $moduleDirectory "$moduleName.psd1"
        Import-Module $manifest -Force -ErrorAction Stop
        if (-not (Test-Path -LiteralPath $directory -PathType Container) -or
            (Test-Path -LiteralPath $database)) {
            throw 'Import must create the directory without creating the database.'
        }
        $acl = Get-Acl -LiteralPath $directory
        $rules = @($acl.GetAccessRules($true, $true, [System.Security.Principal.SecurityIdentifier]))
        if (-not $acl.AreAccessRulesProtected -or @($rules | Where-Object {
            $_.IdentityReference.Value -eq 'S-1-5-32-545'
        }).Count) {
            throw 'The directory must not inherit or grant access to BUILTIN\Users.'
        }
        $service = Get-CimInstance -ClassName Win32_Service -Filter "Name='PowerShellUniversal'"
        $serviceSid = if ($service.StartName -eq 'LocalSystem') {
            'S-1-5-18'
        } elseif ($service) {
            ([System.Security.Principal.NTAccount]::new($service.StartName)).Translate(
                [System.Security.Principal.SecurityIdentifier]
            ).Value
        } else {
            [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        }
        foreach ($sid in @($serviceSid, 'S-1-5-18', 'S-1-5-32-544')) {
            if (-not @($rules | Where-Object {
                $_.IdentityReference.Value -eq $sid -and
                $_.AccessControlType -eq 'Allow' -and
                ($_.FileSystemRights -band [System.Security.AccessControl.FileSystemRights]::Modify) -eq
                    [System.Security.AccessControl.FileSystemRights]::Modify -and
                ($_.InheritanceFlags -band [System.Security.AccessControl.InheritanceFlags]::ObjectInherit)
            }).Count) {
                throw "Directory ACL must grant inheritable read/write access to $sid."
            }
        }
        [System.IO.File]::WriteAllText($database, 'test')
        $fileAcl = Get-Acl -LiteralPath $database
        $users = [System.Security.Principal.SecurityIdentifier]::new('S-1-5-32-545')
        $fileAcl.AddAccessRule([System.Security.AccessControl.FileSystemAccessRule]::new($users, 'Read', 'Allow'))
        Set-Acl -LiteralPath $database -AclObject $fileAcl
        Import-Module $manifest -Force -ErrorAction Stop
        $fileAcl = Get-Acl -LiteralPath $database
        if (-not $fileAcl.AreAccessRulesProtected -or @($fileAcl.GetAccessRules(
            $true, $true, [System.Security.Principal.SecurityIdentifier]
        ) | Where-Object { $_.IdentityReference.Value -eq 'S-1-5-32-545' }).Count) {
            throw 'Reimport must remove unrelated access from an existing database.'
        }
        [System.IO.File]::WriteAllText($extra, 'keep')
        $rejected = $false
        try {
            Import-Module $manifest -Force -ErrorAction Stop
        } catch {
            if ($_.Exception.Message -notmatch 'unrelated file or link') {
                throw
            }
            $rejected = $true
        }
        if (-not $rejected -or -not (Test-Path -LiteralPath $extra)) {
            throw 'Import must reject unrelated files without deleting them.'
        }
        Remove-Item -LiteralPath $extra, $database -Force
        Import-Module $manifest -Force -ErrorAction Stop
        $module = Get-Module $moduleName
        & $module {
            function script:Get-CimInstance { param($ClassName, $Filter) }
            Protect-CalendarDatabaseDirectory
        }
        $currentSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User.Value
        $fallbackRules = (Get-Acl -LiteralPath $directory).GetAccessRules(
            $true, $true, [System.Security.Principal.SecurityIdentifier]
        )
        if (-not @($fallbackRules | Where-Object { $_.IdentityReference.Value -eq $currentSid }).Count) {
            throw 'The importing identity must be granted access when no PSU service exists.'
        }
        Remove-Module $moduleName -Force -ErrorAction SilentlyContinue
        Write-Host "Database directory security verified: $moduleDirectory"
    }

    $env:UDCALENDAR_DATABASE_PATH = Join-Path $testRoot 'not-dedicated.db'
    $rejected = $false
    try {
        Import-Module (Join-Path $root "$moduleName\$moduleName.psd1") -Force -ErrorAction Stop
    } catch {
        if ($_.Exception.Message -notmatch 'dedicated directory named CalendarKit') {
            throw
        }
        $rejected = $true
    }
    if (-not $rejected) {
        throw 'Import must reject a database path outside a dedicated CalendarKit directory.'
    }

    $env:UDCALENDAR_DATABASE_PATH = 'CalendarKit\relative.db'
    $rejected = $false
    try {
        Import-Module (Join-Path $root "$moduleName\$moduleName.psd1") -Force -ErrorAction Stop
    } catch {
        if ($_.Exception.Message -notmatch 'must be absolute') {
            throw
        }
        $rejected = $true
    }
    if (-not $rejected) {
        throw 'Import must reject a relative database path.'
    }
} finally {
    Remove-Module $moduleName -Force -ErrorAction SilentlyContinue
    $env:UDCALENDAR_DATABASE_PATH = $originalPath
    foreach ($file in @($extra, $database)) {
        if (Test-Path -LiteralPath $file) {
            Remove-Item -LiteralPath $file -Force
        }
    }
    if (Test-Path -LiteralPath $directory) {
        Remove-Item -LiteralPath $directory -Force
    }
    if (Test-Path -LiteralPath $testRoot) {
        Remove-Item -LiteralPath $testRoot -Force
    }
}
