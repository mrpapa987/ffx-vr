@echo off
rem Play.cmd - FFX VR: double-click this file (it runs tools\run-ffx.ps1 with PowerShell; the window stays open at the end).
rem Do not double-click the .ps1 files themselves: Windows opens them in Notepad.
setlocal
title FFX VR - play
if not exist "%~dp0tools\run-ffx.ps1" (
    echo tools\run-ffx.ps1 is not next to this file.
    echo Extract the whole zip first ^(right-click it ^> Extract All^), then double-click Play.cmd in the extracted folder.
    echo.
    pause
    exit /b 1
)
echo Starting FFX through Fahrenheit. Leave this window open while you play; when the game closes, it collects the logs.
echo.
set "FFXVR_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%FFXVR_PS%" set "FFXVR_PS=powershell.exe"
"%FFXVR_PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\run-ffx.ps1" %*
echo.
pause
