<#
.SYNOPSIS
    Checks mapped printers for all users on a remote computer.

.DESCRIPTION
    This script retrieves the list of mapped printers for all users on a remote computer.
    It queries the registry to find network printer connections for each user profile.

.PARAMETER ComputerName
    The name of the remote computer to query.

.EXAMPLE
    .\Get-RemoteUserPrinters.ps1 -ComputerName "PC01"
#>

param(
    [Parameter(Mandatory=$true)]
    [string]$ComputerName
)

try {
    # Test if the remote computer is reachable
    if (-not (Test-Connection -ComputerName $ComputerName -Count 1 -Quiet)) {
        Write-Warning "Unable to reach computer: $ComputerName"
        return
    }

    Write-Host "Checking printers for all users on computer '$ComputerName'..." -ForegroundColor Cyan
    Write-Host ("=" * 70) -ForegroundColor Cyan
    Write-Host ""

    # Get all user profiles and their printer connections
    $results = Invoke-Command -ComputerName $ComputerName -ScriptBlock {
        $allUsers = @()
        
        # Get all loaded user hives and local user profiles
        $loadedHives = Get-ChildItem "Registry::HKEY_USERS" | Where-Object {
            $_.Name -match 'S-1-5-21-[\d\-]+-\d{4,}$'
        }

        foreach ($hive in $loadedHives) {
            $sid = $hive.PSChildName
            
            # Try to get username from SID
            try {
                $objSID = New-Object System.Security.Principal.SecurityIdentifier($sid)
                $objUser = $objSID.Translate([System.Security.Principal.NTAccount])
                $username = $objUser.Value
            } catch {
                $username = "Unknown ($sid)"
            }

            # Check for printer connections
            $regPath = "Registry::HKEY_USERS\$sid\Printers\Connections"
            $printers = @()
            
            if (Test-Path $regPath) {
                try {
                    $printerItems = Get-ChildItem -Path $regPath -ErrorAction SilentlyContinue
                    foreach ($item in $printerItems) {
                        $printerName = $item.PSChildName -replace ',','\'
                        $printers += $printerName
                    }
                } catch {
                    # Continue on error
                }
            }

            $allUsers += [PSCustomObject]@{
                UserName = $username
                SID = $sid
                Printers = $printers
            }
        }

        return $allUsers
    } -ErrorAction Continue

    # Display results
    if ($results) {
        foreach ($user in $results) {
            Write-Host "User: " -NoNewline -ForegroundColor Yellow
            Write-Host $user.UserName -ForegroundColor White
            
            if ($user.Printers.Count -gt 0) {
                Write-Host "  Mapped Printers:" -ForegroundColor Green
                foreach ($printer in $user.Printers) {
                    Write-Host "    - $printer" -ForegroundColor White
                }
            } else {
                Write-Host "  No mapped printers found" -ForegroundColor Gray
            }
            Write-Host ""
        }
        
        Write-Host ("=" * 70) -ForegroundColor Cyan
        Write-Host "Total users checked: $($results.Count)" -ForegroundColor Cyan
    } else {
        Write-Warning "No user information retrieved from '$ComputerName'"
    }

} catch {
    Write-Warning "An error occurred: $_"
}