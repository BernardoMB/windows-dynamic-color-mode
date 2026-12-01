<#
.SYNOPSIS
    Sets the Windows 10/11 color mode (apps + system) to Light or Dark.

.DESCRIPTION
    With no -Mode argument the script decides from the current time:
      * between LightStart (default 08:00) and DarkStart (default 18:00) -> Light
      * otherwise                                                        -> Dark
    This makes every run self-correcting: whether it is triggered by the 8am
    trigger, the 6pm trigger, a logon, an unlock, or a missed run that Task
    Scheduler catches up on later, the result is always the mode that matches
    the current time.

.PARAMETER Mode
    Auto (default), Light or Dark.

.PARAMETER LightStart
    Time of day light mode begins (HH:mm). Default 08:00.

.PARAMETER DarkStart
    Time of day dark mode begins (HH:mm). Default 18:00.

.EXAMPLE
    .\Set-ColorMode.ps1               # pick by current time
    .\Set-ColorMode.ps1 -Mode Dark    # force dark
#>
[CmdletBinding()]
param(
    [ValidateSet('Auto', 'Light', 'Dark')]
    [string]$Mode = 'Auto',
    [string]$LightStart = '08:00',
    [string]$DarkStart  = '18:00'
)

$ErrorActionPreference = 'Stop'

$logDir  = Join-Path $env:LOCALAPPDATA 'DynamicColorMode'
$logFile = Join-Path $logDir 'color-mode.log'
function Write-Log([string]$Message) {
    try {
        if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
        $line = '{0}  {1}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Message
        Add-Content -Path $logFile -Value $line -Encoding UTF8
        # keep the log small
        $lines = Get-Content $logFile -ErrorAction SilentlyContinue
        if ($lines.Count -gt 500) { $lines | Select-Object -Last 250 | Set-Content $logFile -Encoding UTF8 }
    } catch { }
    Write-Verbose $Message
}

if ($Mode -eq 'Auto') {
    $now   = (Get-Date).TimeOfDay
    $light = [TimeSpan]::Parse($LightStart)
    $dark  = [TimeSpan]::Parse($DarkStart)
    if ($light -lt $dark) {
        $isLight = ($now -ge $light) -and ($now -lt $dark)
    } else {
        # e.g. light 20:00 -> dark 06:00 (unusual, but handle the wrap)
        $isLight = ($now -ge $light) -or ($now -lt $dark)
    }
    $Mode = if ($isLight) { 'Light' } else { 'Dark' }
}

$value   = if ($Mode -eq 'Light') { 1 } else { 0 }
$regPath = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'

if (-not (Test-Path $regPath)) { New-Item -Path $regPath -Force | Out-Null }

$current = Get-ItemProperty -Path $regPath -ErrorAction SilentlyContinue
$changed = ($current.AppsUseLightTheme -ne $value) -or ($current.SystemUsesLightTheme -ne $value)

Set-ItemProperty -Path $regPath -Name AppsUseLightTheme    -Value $value -Type DWord
Set-ItemProperty -Path $regPath -Name SystemUsesLightTheme -Value $value -Type DWord

if ($changed) {
    # Tell running apps / Explorer / taskbar that the color set changed so they
    # repaint immediately instead of on next sign-in.
    $sig = @'
[DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam,
    string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
'@
    if (-not ('DynamicColorMode.Native' -as [type])) {
        Add-Type -MemberDefinition $sig -Name Native -Namespace DynamicColorMode
    }
    $HWND_BROADCAST   = [IntPtr]0xffff
    $WM_SETTINGCHANGE = 0x001A
    $SMTO_ABORTIFHUNG = 0x0002
    $result = [UIntPtr]::Zero
    [void][DynamicColorMode.Native]::SendMessageTimeout($HWND_BROADCAST, $WM_SETTINGCHANGE,
        [UIntPtr]::Zero, 'ImmersiveColorSet', $SMTO_ABORTIFHUNG, 5000, [ref]$result)
    Write-Log "Switched to $Mode mode."
} else {
    Write-Log "Already in $Mode mode; nothing to do."
}
