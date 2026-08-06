<#
.SYNOPSIS
    Manages the Ivanti (AppSense) agent on Horizon VDI pool VMs: report/start the
    EMCoreService and clear the Communications Agent download cache.

.DESCRIPTION
    Runs opt-in maintenance actions against the AppSense/Ivanti agent on every
    'Available' VM in the specified Horizon VDI pool(s):
      - report the current EMCoreService status,
      - start the EMCoreService where it is stopped,
      - clear the Communications Agent download cache and restart that agent.
    Each action is selected by its own switch, and switches can be combined in a
    single run.

.PARAMETER poolName
    The name(s) of the Horizon VDI pool(s) to target. Accepts an array of pool names.

.PARAMETER report
    When specified, reports the current status of the AppSense EMCoreService on all
    available VMs in the specified pool(s).

.PARAMETER startService
    When specified, starts the AppSense EMCoreService on all available VMs where
    the service is currently stopped.

.PARAMETER clearDownload
    When specified, deletes everything under
    'C:\Program Files\AppSense\Management Center\Communications Agent\download'
    on each available VM, then restarts the Communications Agent (services matching
    'AppSense Cli*'). Use this to clear stale or corrupt agent downloads and force a
    fresh sync from the Management Center.

.EXAMPLE
    .\Invoke-IvantiAgentMaintenance.ps1 -poolName "VDI-Pool-01" -report
    Reports the status of the Ivanti service on all available VMs in VDI-Pool-01.

.EXAMPLE
    .\Invoke-IvantiAgentMaintenance.ps1 -poolName "VDI-Pool-01" -startService
    Starts the Ivanti service on all available VMs in VDI-Pool-01 where it is stopped.

.EXAMPLE
    .\Invoke-IvantiAgentMaintenance.ps1 -poolName "VDI-Pool-01","VDI-Pool-02" -startService -report
    Starts the service and reports status across multiple pools.

.EXAMPLE
    .\Invoke-IvantiAgentMaintenance.ps1 -poolName "VDI-Pool-01" -clearDownload
    Clears the Communications Agent download cache and restarts the agent on all
    available VMs in VDI-Pool-01.

.NOTES
    Requires VMware Horizon PowerCLI module (Get-HVMachine cmdlet).
    Requires appropriate permissions to run remote commands on target VMs.
    Only targets VMs with a basic state of 'Available'.
#>

param(   
    [Parameter(Mandatory=$true)]
    [Array]$poolName,
    
    [Parameter()]
    [switch]$report,

    [Parameter()]
    [switch]$startService,

    [Parameter()]
    [switch]$clearDownload
)

foreach ($pool in $poolName) {
    $vms = (Get-HVMachine -PoolName $pool | Where-Object {$_.base.basicstate -eq 'Available'}).base.name

    if ($startService) {
        Write-Output "Starting service on $pool"
        Invoke-Command -ComputerName $vms -ScriptBlock {If ((Get-service "AppSense EMCoreService").status -eq "stopped"){Start-Service "AppSense EMCoreService"}}
    }
    
    if ($report) {
        Invoke-Command -ComputerName $vms -ScriptBlock {get-service "AppSense EmCoreService"}
    }   

    if ($clearDownload) {
        invoke-command -computername $vms -scriptblock {Get-ChildItem 'C:\Program Files\AppSense\Management Center\Communications Agent\download' | Remove-Item -recurse -force}
        invoke-command -computername $vms -scriptblock {Get-Service "AppSense Cli*" | Restart-Service}
    }
}