@echo off
rem Install.cmd - FFX VR: double-click this file (it runs tools\install-mod.ps1 with PowerShell; the window stays open at the end).
rem Do not double-click the .ps1 files themselves: Windows opens them in Notepad.
setlocal
title FFX VR - install
if not exist "%~dp0tools\install-mod.ps1" (
    echo tools\install-mod.ps1 is not next to this file.
    echo Extract the whole zip first ^(right-click it ^> Extract All^), then double-click Install.cmd in the extracted folder.
    echo.
    pause
    exit /b 1
)
set "FFXVR_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%FFXVR_PS%" set "FFXVR_PS=powershell.exe"
"%FFXVR_PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\install-mod.ps1" %*
echo.
pause
