<#
.SYNOPSIS
    Resets VDI user profile folder permissions when users cannot access their VDIUser folder.

.DESCRIPTION
    This script resolves access issues for VDI user profile folders located at
    \\corp.example.org\dfs\vdiuser. When users report they cannot access their
    VDI folder, this script:

    1. Prompts for and validates the username against Active Directory
    2. Sets the user as the folder owner
    3. Removes explicit (non-inherited) permissions while preserving inherited permissions
    4. Grants the user Full Control with proper inheritance flags
    5. Adds CREATOR OWNER permissions for subfolders/files

    The script runs interactively and allows fixing permissions for multiple users
    in a single session.

.EXAMPLE
    .\Set-VDIProfilePermissions.ps1

    Runs the script interactively. You will be prompted to enter a username,
    confirm the user identity, and the script will reset folder permissions.

.NOTES
    File Name      : Set-VDIProfilePermissions.ps1
    Author         : Example Author
    Created        : 8/16/2016
    Prerequisite   : ActiveDirectory module, write access to \\corp.example.org\dfs\vdiuser

.LINK
    https://github.com/example/de-scripts
#>

Function Get-User
{
  do
  {
    $getuser = Read-Host "Username (leave blank to exit)"
    if ($getuser -eq "")
    {Exit}
    Else
    {
      $filter = "SAMACCOUNTNAME"

      #Checking to see if username exists, if not prompt again
      $username = Get-ADUser -Filter { $filter -like $getuser }
      if ($null -eq $username)
      {
        Write-host "Cannot find user, please verify information"
        $correctuser = "N"
      }
      else
      {
        do
        {
          Write-Host "Name:" $username.Name
          Write-Host "Username:" $username.SAMACCOUNTNAME
          $correctuser = Read-Host "Is this the correct user? (Y/N)"
          Switch ($correctuser)
          {
            "Y" {$getuser = $username.samaccountname;$correctuser = "Y"}
            "N" {Write-Host "Please enter correct information";$correctuser = "N"}
            Default {Write-Host "Incorrect Input";$correctuser = '1'}
          }
        } while ($correctuser -eq '1')
      }
    }
  } while ($correctuser -eq "N")

  Return $getuser
}


Function Set-FolderPermissions
{
  Param
  (
    [Parameter(Mandatory=$true,Position=1)]
    [string]$foldername
  )

  #Fixing permissions on \\corp.example.org\dfs\vdiuser
  $folderPath = "\\corp.example.org\dfs\vdiuser\$foldername"
  $identity = "HOSPITAL\$foldername"

  $permissions = Get-ACL $folderPath | Select-Object -ExpandProperty Access
  if (($permissions.identityreference -like "*HOSPITAL\$foldername*") -OR ($permissions.identityreference -like "*S-*") -OR ($null -eq $permissions.identityreference))
  {
    Write-Host "`nSetting $foldername as folder owner."
    $acl = Get-Acl -Path $folderPath
    $owner = New-Object System.Security.Principal.NTAccount($identity)
    $acl.SetOwner($owner)

    Write-Host "`nRemoving user-specific permissions while preserving inherited permissions."
    $acl.Access | Where-Object { -not $_.IsInherited } | ForEach-Object { $acl.RemoveAccessRule($_) | Out-Null }

    Write-Host "`nGiving $foldername Full Access permissions."
    $userRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
      $identity,
      "FullControl",
      "ContainerInherit,ObjectInherit",
      "None",
      "Allow"
    )
    $acl.AddAccessRule($userRule)

    $creatorRule = New-Object System.Security.AccessControl.FileSystemAccessRule(
      "CREATOR OWNER",
      "FullControl",
      "ContainerInherit,ObjectInherit",
      "InheritOnly",
      "Allow"
    )
    $acl.AddAccessRule($creatorRule)

    Set-Acl -Path $folderPath -AclObject $acl
    Write-Host "Permissions updated successfully."
  }
  Else {Write-Host "Another user has permissions to $folderPath, please manually fix permissions."}
}

<# Main program #>
do
{
  $Folder = Get-User
  Set-FolderPermissions -FolderName $Folder

  do
  {
    $again = Read-Host "Fix permissions for another user? (Y/N)"
    switch ($again)
    {
      {($_ -eq 'Y')} {$continue = 'Y'}
      {($_ -eq 'N')} {$continue = 'N'}
      default {Write-Host "Invalid input."; $continue = '1'}
    }
  } While ($continue -eq '1')
} While ($continue -eq 'Y')