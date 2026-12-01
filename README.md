# Windows Dynamic Color Mode

Automatically switch Windows 10 (and 11) between **Light** and **Dark** mode based on the time of day — like macOS "Auto" appearance, which Windows does not support natively.

- **08:00** → Light mode
- **18:00** → Dark mode
- **At logon** and **on unlock** → the mode that matches the current time
- **Missed runs** (PC off or asleep at 08:00/18:00) run as soon as the PC is available again

The script is *time-aware*: no matter which trigger fires, it reads the clock and applies the correct mode. So a missed or late run can never leave you in the wrong mode.

## Files

| File | Purpose |
| --- | --- |
| `Set-ColorMode.ps1` | Sets the mode. `-Mode Auto` (default) picks by time; `-Mode Light` / `-Mode Dark` force it. `-LightStart` / `-DarkStart` change the switch times. |
| `Run-Hidden.vbs` | Tiny wrapper so the scheduled task runs PowerShell without flashing a console window. Forwards its arguments. |
| `Install.ps1` | Registers (or re-registers) the `DynamicColorMode` scheduled task for the current user and runs it once. `-Uninstall` removes it. |
| `PROMPT.md` | The prompt used to generate this project. |

The mode is set via two per-user registry values under
`HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize`:
`AppsUseLightTheme` and `SystemUsesLightTheme` (`1` = light, `0` = dark).
A `WM_SETTINGCHANGE` / `ImmersiveColorSet` broadcast makes Explorer, the taskbar and open apps repaint immediately.

Every run logs to `%LOCALAPPDATA%\DynamicColorMode\color-mode.log`.

No administrator rights are needed — everything is per-user.

## Install (quick)

1. Clone or copy this folder somewhere permanent (the task points to these files, so don't move them afterwards — re-run the installer if you do):

   ```powershell
   git clone https://github.com/BernardoMB/windows-dynamic-color-mode.git "$HOME\Documents\windows-dynamic-color-mode"
   ```

2. Run the installer from that folder:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1
   ```

   Custom times:

   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 -LightTime 07:30 -DarkTime 19:00
   ```

3. Verify:

   ```powershell
   Get-ScheduledTask -TaskName DynamicColorMode | Get-ScheduledTaskInfo
   Get-ItemProperty HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize | Select-Object AppsUseLightTheme, SystemUsesLightTheme
   Get-Content "$env:LOCALAPPDATA\DynamicColorMode\color-mode.log" -Tail 5
   ```

   Between 08:00 and 18:00 both values should be `1`; otherwise `0`.

### Uninstall

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1 -Uninstall
```

## Install manually with Task Scheduler (GUI)

If you prefer to click through it:

1. Open **Task Scheduler** (`taskschd.msc`) → **Create Task…** (not "Basic Task").
2. **General**: Name `DynamicColorMode`; "Run only when user is logged on"; do **not** tick "Run with highest privileges".
3. **Triggers** → add four:
   - *On a schedule* → Daily → 08:00:00
   - *On a schedule* → Daily → 18:00:00
   - *At log on* → Specific user: you
   - *On workstation unlock* → Specific user: you
4. **Actions** → *Start a program*:
   - Program: `wscript.exe`
   - Arguments: `"C:\path\to\windows-dynamic-color-mode\Run-Hidden.vbs"`
   - Start in: `C:\path\to\windows-dynamic-color-mode`
5. **Conditions**: untick "Start the task only if the computer is on AC power".
6. **Settings**: tick **"Run task as soon as possible after a scheduled start is missed"**; "If the task is already running" → *Do not start a new instance*.
7. OK, then right-click the task → **Run** to apply immediately.

## Manual use

```powershell
.\Set-ColorMode.ps1              # auto, by time
.\Set-ColorMode.ps1 -Mode Dark   # force dark
.\Set-ColorMode.ps1 -Mode Light  # force light
```

Note: a forced mode lasts until the next trigger (08:00, 18:00, logon or unlock), which re-applies the time-based mode.

## Prompt for an AI agent to install it

Paste this into a coding agent (e.g. Claude Code) running on the target Windows machine:

```text
Install the "Windows Dynamic Color Mode" project on this machine.
1. Clone https://github.com/BernardoMB/windows-dynamic-color-mode into
   $HOME\Documents\windows-dynamic-color-mode (skip if it already exists; pull instead).
2. From that folder run:
   powershell -NoProfile -ExecutionPolicy Bypass -File .\Install.ps1
   (Use -LightTime / -DarkTime if I asked for different switch times.)
3. Verify:
   - Get-ScheduledTask -TaskName DynamicColorMode exists, is Ready, and has 4 triggers
     (daily 08:00, daily 18:00, at logon, on unlock) with StartWhenAvailable = True.
   - HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize has
     AppsUseLightTheme and SystemUsesLightTheme both = 1 if the local time is between
     08:00 and 18:00, otherwise both = 0.
   - %LOCALAPPDATA%\DynamicColorMode\color-mode.log has a fresh entry.
4. Report the task status, the current registry values, the local time, and whether
   the mode is correct. Do not require admin rights; everything is per-user.
```
