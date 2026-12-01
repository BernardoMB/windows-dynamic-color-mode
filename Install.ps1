<#
.SYNOPSIS
    Registers the "DynamicColorMode" scheduled task for the current user.

.DESCRIPTION
    One task with four triggers, all of which run the same time-aware script:
      * Daily at 08:00  (-> Light)
      * Daily at 18:00  (-> Dark)
      * At logon of the current user
      * On workstation unlock (covers waking from sleep / returning to the PC)
    "Run task as soon as possible after a scheduled start is missed" is on, so
    if the PC was off/asleep at 08:00 or 18:00 the run happens when it is back.
    Because the script always looks at the clock, any trigger sets the right mode.

    Re-running Install.ps1 replaces the existing task. Use -Uninstall to remove it.
#>
[CmdletBinding()]
param(
    [string]$LightTime = '08:00',
    [string]$DarkTime  = '18:00',
    [string]$TaskName  = 'DynamicColorMode',
    [switch]$Uninstall
)

$ErrorActionPreference = 'Stop'

if ($Uninstall) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "Removed scheduled task '$TaskName'."
    return
}

$here    = Split-Path -Parent $MyInvocation.MyCommand.Path
$ps1     = Join-Path $here 'Set-ColorMode.ps1'
$vbs     = Join-Path $here 'Run-Hidden.vbs'
$user    = "$env:USERDOMAIN\$env:USERNAME"

foreach ($f in $ps1, $vbs) { if (-not (Test-Path $f)) { throw "Missing $f" } }

# wscript + VBS wrapper = no console window flash. Times are forwarded to the script.
$action = New-ScheduledTaskAction -Execute 'wscript.exe' `
    -Argument "`"$vbs`" -LightStart $LightTime -DarkStart $DarkTime" `
    -WorkingDirectory $here

$triggers = @(
    (New-ScheduledTaskTrigger -Daily -At $LightTime),
    (New-ScheduledTaskTrigger -Daily -At $DarkTime),
    (New-ScheduledTaskTrigger -AtLogOn -User $user)
)

# Session-unlock trigger (no dedicated cmdlet; build the CIM instance directly).
try {
    $stateClass = Get-CimClass -Namespace ROOT\Microsoft\Windows\TaskScheduler -ClassName MSFT_TaskSessionStateChangeTrigger
    $unlock = New-CimInstance -CimClass $stateClass -ClientOnly
    $unlock.StateChange = 8   # TASK_SESSION_UNLOCK
    $unlock.UserId      = $user
    $unlock.Enabled     = $true
    $triggers += $unlock
} catch {
    Write-Warning "Could not add unlock trigger: $($_.Exception.Message)"
}

$settings = New-ScheduledTaskSettingsSet `
    -StartWhenAvailable `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 5) `
    -MultipleInstances IgnoreNew

$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Limited

Register-ScheduledTask -TaskName $TaskName `
    -Description "Switches Windows color mode: Light from $LightTime, Dark from $DarkTime. Runs at logon/unlock too." `
    -Action $action -Trigger $triggers -Settings $settings -Principal $principal -Force | Out-Null

Write-Host "Registered scheduled task '$TaskName' for $user (Light $LightTime / Dark $DarkTime)."

# Apply the right mode immediately.
Start-ScheduledTask -TaskName $TaskName
Write-Host "Triggered an immediate run. Log: $env:LOCALAPPDATA\DynamicColorMode\color-mode.log"
