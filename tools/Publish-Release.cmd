@echo off
rem Publish-Release.cmd - double-click to make and publish a release (runs tools\publish-release.ps1; it asks before
rem anything that cannot be taken back). Add -DryRun to try it: Publish-Release.cmd -DryRun
setlocal
title FFX VR - publish a release
set "FFXVR_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%FFXVR_PS%" set "FFXVR_PS=powershell.exe"
"%FFXVR_PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0publish-release.ps1" %*
set "RC=%ERRORLEVEL%"
echo.
pause
exit /b %RC%
