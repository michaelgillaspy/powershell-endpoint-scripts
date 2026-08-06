<#
.SYNOPSIS
    Creates an OU and assigns granular Active Directory permissions to users and/or groups
.DESCRIPTION
    This script creates an Organizational Unit and delegates specific permissions
    to designated users and/or groups based on the permission matrix provided.
    At least one of -Users or -Groups must be specified.
.PARAMETER OUName
    Name of the OU to create
.PARAMETER OUPath
    Parent path where the OU will be created (e.g., "DC=contoso,DC=com")
.PARAMETER Users
    One or more AD user names to grant permissions to
.PARAMETER Groups
    One or more AD group names to grant permissions to
.PARAMETER FullControl
    If specified, grants Full Control instead of the default granular permissions
.PARAMETER MaxWaitSeconds
    Maximum time to wait for OU creation (default: 120 seconds)
#>

param(   
    [Parameter(Mandatory=$true)]
    [string]$OUName,    
    
    [Parameter(Mandatory=$true)]
    [string]$OUPath,
    
    [Parameter(Mandatory=$false)]
    [string[]]$Users,
    
    [Parameter(Mandatory=$false)]
    [string[]]$Groups,

    [switch]$FullControl,
    
    [Parameter(Mandatory=$false)]
    [int]$MaxWaitSeconds = 120
)

if (-not $Users -and -not $Groups) {
    throw "At least one of -Users or -Groups must be specified."
}

# Import required modules
Import-Module ActiveDirectory
Import-Module C:\WINDOWS\system32\WindowsPowerShell\v1.0\Modules\Microsoft.PowerShell.Security\Microsoft.PowerShell.Security.psd1

Function Set-OUPermissions {
    param(
        [Parameter(Mandatory=$true)]
        [System.Security.Principal.IdentityReference]$Identity,

        [Parameter(Mandatory=$true)]
        [string]$DisplayName,

        [Parameter(Mandatory=$true)]
        [string]$OUADSIPath,

        [switch]$FullControl
    )

    Write-Host "Applying permissions for : $DisplayName" -ForegroundColor Cyan

    $acl = Get-ACL -path $OUADSIPath  
    if ($FullControl) {
        #Full Control - This object and all descendent objects
            $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $Identity,
            [System.DirectoryServices.ActiveDirectoryRights]::GenericAll,
            [System.Security.AccessControl.AccessControlType]::Allow,
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        )
        $acl.AddAccessRule($ace)
        Write-Host "  Full Control" -ForegroundColor Green
    } else {
        #GUIDs for specific permissions
        $guidMap = @{
            'Computer' = [Guid]'bf967a86-0de6-11d0-a285-00aa003049e2'
            'User'     = [Guid]'bf967aba-0de6-11d0-a285-00aa003049e2'
        }

        #1. List Contents - This object and all descendant objects
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $Identity,
            [System.DirectoryServices.ActiveDirectoryRights]::ListChildren,
            [System.Security.AccessControl.AccessControlType]::Allow,
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        )
        $acl.AddAccessRule($ace)
        Write-Host "  List Contents" -ForegroundColor Green

        #2. Read All Properties - This object and all descendant objects
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $Identity,
            [System.DirectoryServices.ActiveDirectoryRights]::ReadProperty,
            [System.Security.AccessControl.AccessControlType]::Allow,
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        )
        $acl.AddAccessRule($ace)
        Write-Host "  Read All Properties" -ForegroundColor Green

        #3. Create Computer Objects - This object and all descendant objects
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $Identity,
            [System.DirectoryServices.ActiveDirectoryRights]::CreateChild,
            [System.Security.AccessControl.AccessControlType]::Allow,
            $guidMap['Computer'],
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        )
        $acl.AddAccessRule($ace)
        Write-Host "  Create Computer Objects" -ForegroundColor Green

        #4. Delete Computer Objects - This object and all descendant objects
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $Identity,
            [System.DirectoryServices.ActiveDirectoryRights]::DeleteChild,
            [System.Security.AccessControl.AccessControlType]::Allow,
            $guidMap['Computer'],
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        )
        $acl.AddAccessRule($ace)
        Write-Host "  Delete Computer Objects" -ForegroundColor Green

        #5. Write All Properties - All descendant objects (Descendant only)
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $Identity,
            [System.DirectoryServices.ActiveDirectoryRights]::WriteProperty,
            [System.Security.AccessControl.AccessControlType]::Allow,
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::Descendents
        )
        $acl.AddAccessRule($ace)
        Write-Host "  Write All Properties (Descendant objects)" -ForegroundColor Green

        #6. Read Permissions - This object and all descendant objects
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $Identity,
            [System.DirectoryServices.ActiveDirectoryRights]::ReadControl,
            [System.Security.AccessControl.AccessControlType]::Allow,
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        )
        $acl.AddAccessRule($ace)
        Write-Host "  Read Permissions" -ForegroundColor Green

        #7. Reset Password - Descendant Computer objects only
        $resetPasswordGuid = [Guid]'00299570-246d-11d0-a768-00aa006e0529'
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $Identity,
            [System.DirectoryServices.ActiveDirectoryRights]::ExtendedRight,
            [System.Security.AccessControl.AccessControlType]::Allow,
            $resetPasswordGuid,
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::Descendents,
            $guidMap['Computer']
        )
        $acl.AddAccessRule($ace)
        Write-Host "  Reset Password (Computer objects)" -ForegroundColor Green
    }

    #Apply the ACL
    Write-Host "  Applying ACL to OU..." -ForegroundColor Cyan
    Set-Acl -Path $OUADSIPath -AclObject $acl

    #Verify the permissions were applied
    Write-Host "  Verifying permissions..." -ForegroundColor Cyan
    Start-Sleep -Seconds 2
    $verifyAcl = Get-Acl -Path $OUADSIPath
    $appliedPermissions = $verifyAcl.Access | Where-Object { $_.IdentityReference -like "*$DisplayName*" }

    if ($appliedPermissions) {
        Write-Host "  Permissions verified. Found $($appliedPermissions.Count) ACE entries for $DisplayName" -ForegroundColor Green
        foreach ($perm in $appliedPermissions) {
            Write-Host "    - $($perm.ActiveDirectoryRights) | Inheritance: $($perm.InheritanceType)" -ForegroundColor White
        }
    } else {
        Write-Host "  Warning: Could not verify permissions for $DisplayName" -ForegroundColor Yellow
        Write-Host "  This may be due to permission inheritance or display issues." -ForegroundColor Yellow
    }
}

try {
    # Create the OU
    $ouDN = "OU=$OUName,$OUPath"

    Write-Host "Creating OU: $ouDN" -ForegroundColor Cyan
    New-ADOrganizationalUnit -Name $OUName -Path $OUPath -ProtectedFromAccidentalDeletion $true
    Write-Host "OU created successfully" -ForegroundColor Green

    # Wait for OU to exist and be available
    Write-Host "Waiting for OU to be fully replicated..." -ForegroundColor Cyan
    $ouExists = $false
    $elapsed = 0
    $checkInterval = 5  # Check every 5 seconds

    while (-not $ouExists -and $elapsed -lt $MaxWaitSeconds) {
        try {
            $ou = Get-ADOrganizationalUnit -Identity $ouDN -ErrorAction Stop
            if ($ou) {
                $ouExists = $true
                Write-Host "OU verified and ready!" -ForegroundColor Green
            }
        }
        catch {
            Write-Host "  Waiting for AD Replication... ($elapsed seconds elapsed)" -ForegroundColor Yellow
            Start-Sleep -Seconds $checkInterval
            $elapsed += $checkInterval
        }
    }

    if (-not $ouExists) {
        throw "Timeout: OU did not become available within $MaxWaitSeconds seconds"
    }

    $ouADSIPath = "AD:\$OUPath"

    #Process Users 
    if ($users) {
        #Get the user's SID and identity
        $usernames = $users | Get-ADuser
        Write-Host "Processing users" -ForegroundColor Cyan

        foreach ($user in $usernames) {
            $identity = [System.Security.Principal.IdentityReference]$user.sid
            Write-Host "  User: $($user.Name)" -ForegroundColor White
            Write-Host "  SID: $($user.SID)" -ForegroundColor White

            Set-OUPermissions -Identity $identity -DisplayName $user.SamAccountName -OUADSIPath $ouADSIPath -FullControl:$FullControl
            $processedIdentities += @{ Name = $user.Name; SamAccountName = $user.SamAccountName; Type = 'User' }
        }
        
    }

    if ($groups) {
        Write-Host "Processing Groups" -ForegroundColor Cyan
        $groupinfo = $Groups | Get-ADGroup
        foreach ($group in $groupinfo) {
            Write-Host "`n  Group: $($group.Name) (SID: $($group.SID))" -ForegroundColor White
            $identity = [System.Security.Principal.IdentityReference]$group.SID
            Set-OUPermissions -Identity $identity -DisplayName $group.SamAccountName -OUADSIPath $ouADSIPath -FullControl:$FullControl
            $processedIdentities += @{ Name = $group.Name; SamAccountName = $group.SamAccountName; Type = 'Group' }
        }
    }

    Write-Host "Permissions applied successfully!" -ForegroundColor Green
    Write-Host "Summary:" -ForegroundColor Yellow
    Write-Host "  OU: $ouDN" -ForegroundColor White
    foreach ($entry in $processedIdentities) {
        Write-Host "  $($entry.Type): $($entry.Name) ($($entry.SamAccountName))" -ForegroundColor White
    }
    Write-Host "Note: You may need to enable 'Advanced Features' in ADUC" -ForegroundColor Cyan
    Write-Host "and check the 'Security' tab to view these permissions." -ForegroundColor Cyan
}
catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Stack Trace:' -ForegroundColor Red
    Write-Host $_.ScriptStackTrace -ForegroundColor Red
    exit 1
}