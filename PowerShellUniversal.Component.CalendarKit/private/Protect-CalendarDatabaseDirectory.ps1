function Protect-CalendarDatabaseDirectory {
    <#
.SYNOPSIS
Protects the default CalendarKit database directory on Windows or Linux.
.DESCRIPTION
On Windows, discovers the PowerShellUniversal service account, or uses the
importing account when the service is not installed, then applies restrictive
ACLs. On Linux, restricts the directory and its existing database files to the
current account. Fails if the directory contains unrelated files or links.
.EXAMPLE
Protect-CalendarDatabaseDirectory
# Applies security to the configured default database directory.
.OUTPUTS
None.
#>
    [CmdletBinding()]
    param()

    $configuredPath = Get-UDCalendarDatabasePath
    if (-not [System.IO.Path]::IsPathFullyQualified($configuredPath)) {
        throw "The CalendarKit database path must be absolute: $configuredPath"
    }
    $path = [System.IO.Path]::GetFullPath($configuredPath)
    $directory = [System.IO.Path]::GetDirectoryName($path)
    if (-not $directory -or [System.IO.Path]::GetFileName($directory) -ine 'CalendarKit') {
        throw "The database must be in a dedicated directory named CalendarKit: $path"
    }
    $ancestor = [System.IO.Path]::GetDirectoryName($directory)
    if (-not $ancestor -or -not [System.IO.Directory]::Exists($ancestor)) {
        throw "The parent directory must already exist: $ancestor"
    }
    while ($ancestor) {
        if ([System.IO.File]::GetAttributes($ancestor) -band [System.IO.FileAttributes]::ReparsePoint) {
            throw "The database path must not traverse a link: $ancestor"
        }
        $ancestor = [System.IO.Path]::GetDirectoryName($ancestor)
    }

    if (-not $IsWindows) {
        $testParameters = @{ LiteralPath = $directory }
        if (-not (Test-Path @testParameters)) {
            $null = [System.IO.Directory]::CreateDirectory($directory)
        }
        $directoryParameters = @{ LiteralPath = $directory; Force = $true; ErrorAction = 'Stop' }
        $item = Get-Item @directoryParameters
        if (-not $item.PSIsContainer -or ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
            throw "The CalendarKit database directory must be a real directory, not a link: $directory"
        }
        $directoryMode = [System.IO.UnixFileMode]::UserRead -bor
            [System.IO.UnixFileMode]::UserWrite -bor
            [System.IO.UnixFileMode]::UserExecute
        [System.IO.File]::SetUnixFileMode($directory, $directoryMode)

        $databaseName = [System.IO.Path]::GetFileName($path)
        $permittedNames = @($databaseName, "$databaseName-journal", "$databaseName-wal", "$databaseName-shm")
        $entries = @(Get-ChildItem @directoryParameters)
        foreach ($entry in $entries) {
            if ($entry.PSIsContainer -or ($entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -or
                $entry.Name -notin $permittedNames) {
                throw "The CalendarKit directory contains an unrelated file or link; refusing to change permissions: $($entry.FullName)"
            }
        }

        $fileMode = [System.IO.UnixFileMode]::UserRead -bor [System.IO.UnixFileMode]::UserWrite
        foreach ($entry in $entries) {
            [System.IO.File]::SetUnixFileMode($entry.FullName, $fileMode)
        }
        return
    }

    $serviceParameters = @{ ClassName = 'Win32_Service'; Filter = "Name='PowerShellUniversal'"; ErrorAction = 'Stop' }
    $services = @(Get-CimInstance @serviceParameters)
    if ($services.Count -gt 1) {
        throw 'Multiple PowerShellUniversal services were found; cannot determine the database identity.'
    }
    if ($services.Count -eq 1) {
        $account = $services[0].StartName
        if ([string]::IsNullOrWhiteSpace($account)) {
            throw 'The PowerShellUniversal service account is not configured.'
        }
        $serviceSid = switch ($account) {
            'LocalSystem' { [System.Security.Principal.SecurityIdentifier]::new('S-1-5-18') }
            'NT AUTHORITY\LocalService' { [System.Security.Principal.SecurityIdentifier]::new('S-1-5-19') }
            'NT AUTHORITY\NetworkService' { [System.Security.Principal.SecurityIdentifier]::new('S-1-5-20') }
            default {
                ([System.Security.Principal.NTAccount]::new($account)).Translate(
                    [System.Security.Principal.SecurityIdentifier]
                )
            }
        }
    } else {
        $serviceSid = [System.Security.Principal.WindowsIdentity]::GetCurrent().User
    }

    $systemSid = [System.Security.Principal.SecurityIdentifier]::new('S-1-5-18')
    $adminSid = [System.Security.Principal.SecurityIdentifier]::new('S-1-5-32-544')
    $selectParameters = @{ Unique = $true }
    $allowed = @(@($serviceSid, $systemSid, $adminSid) | Select-Object @selectParameters)
    $security = [System.Security.AccessControl.DirectorySecurity]::new()
    $security.SetAccessRuleProtection($true, $false)
    foreach ($sid in $allowed) {
        $rule = [System.Security.AccessControl.FileSystemAccessRule]::new(
            $sid, 'FullControl', 'ContainerInherit, ObjectInherit', 'None', 'Allow'
        )
        $security.AddAccessRule($rule)
    }

    $testParameters = @{ LiteralPath = $directory }
    if (-not (Test-Path @testParameters)) {
        $null = [System.IO.FileSystemAclExtensions]::CreateDirectory($security, $directory)
    }
    $itemParameters = @{ LiteralPath = $directory; Force = $true; ErrorAction = 'Stop' }
    $item = Get-Item @itemParameters
    if (-not $item.PSIsContainer -or ($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)) {
        throw "The CalendarKit database directory must be a real directory, not a link: $directory"
    }
    $databaseName = [System.IO.Path]::GetFileName($path)
    $permittedNames = @($databaseName, "$databaseName-journal", "$databaseName-wal", "$databaseName-shm")
    $entries = @(Get-ChildItem @itemParameters)
    foreach ($entry in $entries) {
        if ($entry.PSIsContainer -or ($entry.Attributes -band [System.IO.FileAttributes]::ReparsePoint) -or
            $entry.Name -notin $permittedNames) {
            throw "The CalendarKit directory contains an unrelated file or link; refusing to change permissions: $($entry.FullName)"
        }
    }

    $aclParameters = @{ LiteralPath = $directory; ErrorAction = 'Stop' }
    $existingAcl = Get-Acl @aclParameters
    $owner = $existingAcl.GetOwner([System.Security.Principal.SecurityIdentifier])
    if ($owner -notin $allowed) {
        throw "The CalendarKit directory owner is not trusted: $owner. An administrator must transfer ownership before importing."
    }
    foreach ($entry in $entries) {
        $aclParameters.LiteralPath = $entry.FullName
        $existingAcl = Get-Acl @aclParameters
        $owner = $existingAcl.GetOwner([System.Security.Principal.SecurityIdentifier])
        if ($owner -notin $allowed) {
            throw "The database file owner is not trusted: $owner. An administrator must transfer ownership before importing."
        }
    }
    $aclParameters.LiteralPath = $directory
    $aclParameters.AclObject = $security
    Set-Acl @aclParameters
    foreach ($entry in $entries) {
        $fileSecurity = [System.Security.AccessControl.FileSecurity]::new()
        $fileSecurity.SetAccessRuleProtection($true, $false)
        foreach ($sid in $allowed) {
            $rule = [System.Security.AccessControl.FileSystemAccessRule]::new($sid, 'FullControl', 'Allow')
            $fileSecurity.AddAccessRule($rule)
        }
        $aclParameters.LiteralPath = $entry.FullName
        $aclParameters.AclObject = $fileSecurity
        Set-Acl @aclParameters
    }
}
