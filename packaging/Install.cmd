@echo off
rem Install.cmd - FFX VR: double-click this file (it runs tools\install-mod.ps1 with PowerShell; the window stays open at the end).
rem From a terminal or a script: Install.cmd -NonInteractive never asks and does not wait for a key; the exit code is the installer's.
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
rem The installer's exit code, saved at once: in a .cmd file every set (also the next line's) resets ERRORLEVEL.
set "FFXVR_RC=%ERRORLEVEL%"
rem No "Press any key" at the end when -NonInteractive is among the arguments (from -NonI on, in any letter case): a script
rem that runs Install.cmd must not hang on it. Each argument is looked at with its quotes taken off, inside quotes again
rem (so a space or an ampersand in one does no harm); shift /1 leaves this file's own path (argument 0) alone.
set "FFXVR_NOPAUSE="
:ffxvr_next_arg
if "%~1"=="" goto ffxvr_args_done
set "FFXVR_ARG=%~1"
if /i "%FFXVR_ARG:~0,5%"=="-NonI" set "FFXVR_NOPAUSE=1"
shift /1
goto ffxvr_next_arg
:ffxvr_args_done
echo.
if not defined FFXVR_NOPAUSE pause
exit /b %FFXVR_RC%
