<#
.SYNOPSIS
    Creates an OU and assigns granular Active Directory permissions to a group
.DESCRIPTION
    This script creates an Organizational Unit and delegates specific permissions
    to a designated group based on the permission matrix provided
.PARAMETER OUName
    Name of the OU to create
.PARAMETER OUPath
    Parent path where the OU will be created (e.g., "DC=contoso,DC=com")
.PARAMETER userName
    Name of the group to grant permissions to
.PARAMETER MaxWaitSeconds
    Maximum time to wait for OU creation (default: 60 seconds)
#>

param(   
    [Parameter(Mandatory=$true)]
    [string]$OUPath,
    
    [Parameter(Mandatory=$true)]
    [string[]]$Users,
    
    [Parameter(Mandatory=$false)]
    [int]$MaxWaitSeconds = 120
)

# Import required modules
Import-Module ActiveDirectory
Import-Module C:\WINDOWS\system32\WindowsPowerShell\v1.0\Modules\Microsoft.PowerShell.Security\Microsoft.PowerShell.Security.psd1

try {
    $usernames = $users | Get-ADuser
    $ouADSIPath = "AD:\$OUPath"

    foreach ($user in $usernames){
        # Get the user's SID and identity
        Write-Host "Retrieving user information..." -ForegroundColor Cyan
        $username = $user.SamAccountName
        $userIdentity = [System.Security.Principal.IdentityReference]$user.sid
        Write-Host "  User: $($user.Name)" -ForegroundColor White
        Write-Host "  SID: $($user.SID)" -ForegroundColor White
        
        # Get the OU's distinguished name path for ACL
        Write-Host "Retrieving current ACL..." -ForegroundColor Cyan
        $acl = Get-Acl -Path $ouADSIPath
        
        Write-Host "Current ACL has $($acl.Access.Count) entries" -ForegroundColor White
        
        Write-Host "Applying permissions to user: $userName" -ForegroundColor Cyan
        
        # GUIDs for specific permissions
        $guidMap = @{
            'Computer' = [Guid]'bf967a86-0de6-11d0-a285-00aa003049e2'
            'User' = [Guid]'bf967aba-0de6-11d0-a285-00aa003049e2'
        }

        # 1. List Contents - This object and all descendant objects
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $userIdentity,
            [System.DirectoryServices.ActiveDirectoryRights]::ListChildren,
            [System.Security.AccessControl.AccessControlType]::Allow,
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        )
        $acl.AddAccessRule($ace)
        Write-Host "List Contents" -ForegroundColor Green
        
        # 2. Read All Properties - This object and all descendant objects
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $userIdentity,
            [System.DirectoryServices.ActiveDirectoryRights]::ReadProperty,
            [System.Security.AccessControl.AccessControlType]::Allow,
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        )
        $acl.AddAccessRule($ace)
        Write-Host "Read All Properties" -ForegroundColor Green
        
        # 3. Create Computer Objects - This object and all descendant objects
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $userIdentity,
            [System.DirectoryServices.ActiveDirectoryRights]::CreateChild,
            [System.Security.AccessControl.AccessControlType]::Allow,
            $guidMap['Computer'],
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        )
        $acl.AddAccessRule($ace)
        Write-Host "Create Computer Objects" -ForegroundColor Green
        
        # 4. Delete Computer Objects - This object and all descendant objects
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $userIdentity,
            [System.DirectoryServices.ActiveDirectoryRights]::DeleteChild,
            [System.Security.AccessControl.AccessControlType]::Allow,
            $guidMap['Computer'],
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        )
        $acl.AddAccessRule($ace)
        Write-Host "Delete Computer Objects" -ForegroundColor Green
        
        # 5. Write All Properties - All descendant objects (Descendant only)
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $userIdentity,
            [System.DirectoryServices.ActiveDirectoryRights]::WriteProperty,
            [System.Security.AccessControl.AccessControlType]::Allow,
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::Descendents
        )
        $acl.AddAccessRule($ace)
        Write-Host "Write All Properties (Descendant objects)" -ForegroundColor Green
        
        # 6. Read Permissions - This object and all descendant objects
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $userIdentity,
            [System.DirectoryServices.ActiveDirectoryRights]::ReadControl,
            [System.Security.AccessControl.AccessControlType]::Allow,
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::All
        )
        $acl.AddAccessRule($ace)
        Write-Host "Read Permissions" -ForegroundColor Green
        
        # 7. Reset Password - Descendant Computer objects only
        $resetPasswordGuid = [Guid]'00299570-246d-11d0-a768-00aa006e0529'
        $ace = New-Object System.DirectoryServices.ActiveDirectoryAccessRule(
            $userIdentity,
            [System.DirectoryServices.ActiveDirectoryRights]::ExtendedRight,
            [System.Security.AccessControl.AccessControlType]::Allow,
            $resetPasswordGuid,
            [System.DirectoryServices.ActiveDirectorySecurityInheritance]::Descendents,
            $guidMap['Computer']
        )
        $acl.AddAccessRule($ace)
        Write-Host "Reset Password (Computer objects)" -ForegroundColor Green
        
        # Apply the ACL
        Write-Host "Applying ACL to OU..." -ForegroundColor Cyan
        Set-Acl -Path $ouADSIPath -AclObject $acl

        # Verify the permissions were applied
        Write-Host "Verifying permissions..." -ForegroundColor Cyan
        Start-Sleep -Seconds 2
        $verifyAcl = Get-Acl -Path $ouADSIPath
        $groupPermissions = $verifyAcl.Access | Where-Object { $_.IdentityReference -like "*$userName*" }

        if ($groupPermissions) {
            Write-Host "Permissions verified. Found $($groupPermissions.Count) ACE entries for $userName" -ForegroundColor Green
            Write-Host "Applied permissions:" -ForegroundColor Yellow
            foreach ($perm in $groupPermissions) {
                Write-Host "  - $($perm.ActiveDirectoryRights) | Inheritance: $($perm.InheritanceType)" -ForegroundColor White
            }
        } else {
            Write-Host "Warning: Could not verify permissions for $userName" -ForegroundColor Yellow
            Write-Host "This may be due to permission inheritance or display issues." -ForegroundColor Yellow
        }
    }
    

    Write-Host "Permissions applied successfully!" -ForegroundColor Green
    Write-Host "Summary:" -ForegroundColor Yellow
    Write-Host "  OU: $ouDN" -ForegroundColor White
    Write-Host "  Group: $userName ($($group.SID))" -ForegroundColor White
    Write-Host "Note: You may need to enable 'Advanced Features' in ADUC" -ForegroundColor Cyan
    Write-Host "and check the 'Security' tab to view these permissions." -ForegroundColor Cyan
}
catch {
    Write-Host "Error: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Stack Trace:' -ForegroundColor Red
    Write-Host $_.ScriptStackTrace -ForegroundColor Red
    exit 1
}