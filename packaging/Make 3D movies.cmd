@echo off
rem Make 3D movies.cmd - FFX VR: make the depth for the game's movies (FMVs), for F8 > Movies > "Movies in 3D" (runs
rem tools\convert-fmv-depth.ps1 with PowerShell; the window stays open at the end).
rem Do not double-click the .ps1 files themselves: Windows opens them in Notepad.
setlocal
title FFX VR - make 3D movies
if not exist "%~dp0tools\convert-fmv-depth.ps1" (
    echo tools\convert-fmv-depth.ps1 is not next to this file.
    echo Extract the whole zip first ^(right-click it ^> Extract All^), then use Make 3D movies.cmd in the extracted folder.
    echo.
    pause
    exit /b 1
)
echo FFX VR - make 3D movies: depth for the game's movies, made on THIS PC from YOUR copy of the game
echo.
echo What it needs:
echo   - an NVIDIA graphics card with 8 GB of video memory or more, and a current driver
echo   - Python 3.10 to 3.13:  winget install Python.Python.3.12
echo   - ffmpeg:               winget install Gyan.FFmpeg
echo     ^(after installing either, close this window and double-click Make 3D movies.cmd again^)
echo   - disk: about 5 GB for its own Python environment ^(in %%LOCALAPPDATA%%\ffxvr^), plus about 1.5 GB for the depth
echo   - time: about 40 minutes for all the movies ^(the first run also downloads about 3 GB^)
echo   - FFX VR installed in the game ^(Install.cmd^); the game itself may stay closed
echo.
echo The depth is made from Square Enix's videos: it stays on this PC. Never share or upload it.
echo.
set "FFXVR_ARGS="
choice /c YPN /n /m "Y: make them all now.  P: a quick preview first (two movies and two check videos).  N: not now.  [Y/P/N] "
rem choice's answer saved at once: in a .cmd file every set (also the next line's) resets ERRORLEVEL. Y is 1, P is 2; N, Ctrl+C
rem or anything else ends here without converting.
set "FFXVR_CH=%ERRORLEVEL%"
if not "%FFXVR_CH%"=="1" if not "%FFXVR_CH%"=="2" exit /b 0
if "%FFXVR_CH%"=="2" set "FFXVR_ARGS=-Preview"
echo.
set "FFXVR_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%FFXVR_PS%" set "FFXVR_PS=powershell.exe"
"%FFXVR_PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\convert-fmv-depth.ps1" %FFXVR_ARGS% %*
set "FFXVR_RC=%ERRORLEVEL%"
echo.
if "%FFXVR_RC%"=="0" if defined FFXVR_ARGS (
    echo Preview done: look at the check videos in the mod's fmvdepth\preview\ folder ^(the path is above^).
    echo Then double-click Make 3D movies.cmd again and choose Y for all the movies.
)
if "%FFXVR_RC%"=="0" if not defined FFXVR_ARGS (
    echo Done. In the game: F8 ^> Movies ^> tick "Movies in 3D (needs the depth pack)".
)
pause
exit /b %FFXVR_RC%
