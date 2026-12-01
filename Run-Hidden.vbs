' Launches Set-ColorMode.ps1 without flashing a console window.
' Any arguments are forwarded to the PowerShell script, e.g.
'   wscript.exe Run-Hidden.vbs -LightStart 07:30 -DarkStart 19:00
Dim fso, scriptDir, ps1, shell, args, i
Set fso = CreateObject("Scripting.FileSystemObject")
scriptDir = fso.GetParentFolderName(WScript.ScriptFullName)
ps1 = scriptDir & "\Set-ColorMode.ps1"
args = ""
For i = 0 To WScript.Arguments.Count - 1
    args = args & " """ & WScript.Arguments(i) & """"
Next
Set shell = CreateObject("WScript.Shell")
shell.Run "powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File """ & ps1 & """" & args, 0, True
