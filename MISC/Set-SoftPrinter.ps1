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
    $path = "C:\ProgramData\SoftPrinting"
    $logFile = "SoftPrinter.log"
    $logPath = "$path\$logFile"

    # Create log file if it doesn't exist
    if (-not (Test-path $path)){
    	New-Item -Name 'SoftPrinting' -Path "C:\ProgramData" -Type Directory -Force -Confirm:$false | Out-Null
    }
    
    if (-not (Test-Path $path\$logFile)) {
    	New-Item -Path $path -Name $logfile -ItemType File -Force -Confirm:$false | Out-Null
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
$ConfigFile = "C:\ProgramData\SoftPrinting\PrintersToAdd.txt"

if (Test-Path $ConfigFile) {
    try {
        $ConfigContent = Get-Content -Path $ConfigFile
        $PrintersToAdd = @()

        foreach ($line in $ConfigContent) {
            $line = $line.Trim()
            $PrintersToAdd += $line
        }

        Write-PrinterLog "Adding $PrintersToAdd"
    } catch {
        Write-PrinterLog "Error reading config file: $($_.Exception.Message)"
    }
} else {
    Write-PrinterLog "Config file not found: $ConfigFile"
    Exit
}

#Set config file name
$deviceOptions = $env:COMPUTERNAME + "-DeviceOptions.xml"

#Path to config file
$path = "$env:ProgramData\SoftComputer\SoftID.NET\LIVE2\Settings"

if (Test-Path $path\$deviceOptions){
    try{
        #Get config file
        [xml]$softConfig = Get-Content $path\$deviceOptions
        $node = $softConfig.deviceoptions.deviceoptions | Where-Object {$_.Name -eq 'BluetoothPrinterName'}
        
        #Set BluetoothPrinterName to the printer found in $configFile
        $node.value = "$PrintersToAdd"
        $softConfig.save("$path\$deviceOptions")
        Write-PrinterLog "Added $printerstoadd"
    } catch {
        Write-PrinterLog "Error writing to config file: $($_.Exception.Message)"
    }
} else {
    Write-PrinterLog "SoftID Fonfig file not found: $path\$deviceOptions"
}

# === CLEANUP AND COMPLETION ===
# Log script completion and perform cleanup operations
Write-PrinterLog "Script Finished $(Get-Date -Format 'M/d/yyyy h:mm:ss tt')"

# Release COM objects to prevent memory leaks
if ($WshNetwork) {
    [System.Runtime.Interopservices.Marshal]::ReleaseComObject($WshNetwork) | Out-Null
}