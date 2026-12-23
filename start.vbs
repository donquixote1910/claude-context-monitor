' Launch context-monitor.ps1 without any console window.
Set fso = CreateObject("Scripting.FileSystemObject")
Set sh  = CreateObject("WScript.Shell")
dir = fso.GetParentFolderName(WScript.ScriptFullName)

argStr = ""
For i = 0 To WScript.Arguments.Count - 1
    argStr = argStr & " " & WScript.Arguments(i)
Next

sh.Run "powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\context-monitor.ps1""" & argStr, 0, False
