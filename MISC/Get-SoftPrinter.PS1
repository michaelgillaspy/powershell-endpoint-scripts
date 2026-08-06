# Location-Based Printer Management Script for SoftID Printers
# Automatically manages network printers based on location-specific configuration files
# Relies on another script running in Ivanti to set the ORGLBP environment variable

# Configure error handling to continue script execution on non-critical errors
$ErrorActionPreference = "SilentlyContinue"

# Text file logging function - writes timestamped entries to printer log file
# Supports both regular messages and header format with separator lines
function Write-PrinterLog {
    param(
        [string]$Message,
        [switch]$IsHeader
    )
    $logfolder = "C:\ProgramData\SoftPrinting"
    $logFile = "SoftPrinter.log"
    $logPath = "$logfolder\$logFile"

    # Create log file if it doesn't exist
    if (-not (Test-path $logfolder)){
    	New-Item -Name 'SoftPrinting' -Path "C:\ProgramData" -Type Directory -Force -Confirm:$false | Out-Null
    }
    
    if (-not (Test-Path $logfolder\$logFile)) {
    	New-Item -Path $logfolder -Name $logfile -ItemType File -Force -Confirm:$false | Out-Null
    }

    if ($IsHeader) {
        # Write log header with separator line and timestamp
        Add-Content -Path $LogPath -Value "**********************"
        Add-Content -Path $LogPath -Value "$(Get-Date -Format 'M/d/yyyy h:mm:ss tt')"
    } else {
        Add-Content -Path $LogPath -Value $Message
    }
}

# === INITIALIZATION ===
# Initialize logging system and write startup entries
Write-PrinterLog -IsHeader

# === CONFIGURATION PROCESSING ===
# Read location-specific printer configuration from AppSense directory structure
$ConfigFile = "\\corp.example.org\dfs\Applications\SoftComputer\SoftPrinters\$env:ORGLBP.txt"
$filepath = "C:\ProgramData\SoftPrinting"

if (Test-Path $ConfigFile) {
    try {
        $ConfigContent = Get-Content -Path $ConfigFile
        $PrintersToAdd = @()

        foreach ($line in $ConfigContent) {
            $line = $line.Trim()
            $PrintersToAdd += $line
        }

        Write-PrinterLog "Addings $PrintersToAdd to PrinterstoAdd.txt"
        $printersToAdd | Out-File "$filepath\PrintersToAdd.txt"
    } catch {
        Write-PrinterLog "Error reading config file: $($_.Exception.Message)"
    }
} else {
    Write-PrinterLog "Config file not found: $ConfigFile"
    Exit
}