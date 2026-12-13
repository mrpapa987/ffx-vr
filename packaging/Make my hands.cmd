@echo off
rem Make my hands.cmd - FFX VR: make a pair of VR hands from a character model you own (runs tools\import-hands.ps1 with
rem PowerShell; the window stays open at the end). Drag a .obj file onto this file, or double-click it and give the path.
rem Do not double-click the .ps1 files themselves: Windows opens them in Notepad.
setlocal
title FFX VR - make my hands
if not exist "%~dp0tools\import-hands.ps1" (
    echo tools\import-hands.ps1 is not next to this file.
    echo Extract the whole zip first ^(right-click it ^> Extract All^), then use Make my hands.cmd in the extracted folder.
    echo.
    pause
    exit /b 1
)
echo FFX VR - make a pair of VR hands from a character model YOU OWN
echo.
echo It needs the model as a Wavefront .obj file ^(a full body in a T or A pose, Y up^) with its .mtl and textures
echo beside it, and Python 3 with numpy ^(if they are missing, it says how to install them^).
echo If the file's path has an ^& in it, do not drop it here: double-click Make my hands.cmd and paste the path instead.
echo.
echo KEEP THE PACK PRIVATE. It is made from someone else's model ^(a game's character, most likely^): it stays on
echo this PC. Never share or upload it. The mod's installer and release tools never copy or delete it.
echo.
set "FFXVR_OBJ=%~1"
if not defined FFXVR_OBJ set /p "FFXVR_OBJ=The .obj file (drag it into this window, or paste its path), then Enter: "
if not defined FFXVR_OBJ (
    echo No model given.
    echo.
    pause
    exit /b 1
)
set "FFXVR_OBJ=%FFXVR_OBJ:"=%"
if not exist "%FFXVR_OBJ%" (
    echo No such file: "%FFXVR_OBJ%"
    echo.
    pause
    exit /b 1
)
set "FFXVR_NAME="
set /p "FFXVR_NAME=A name for the pack (letters, digits, - or _; just Enter for mine): "
if not defined FFXVR_NAME set "FFXVR_NAME=mine"
set "FFXVR_NAME=%FFXVR_NAME:"=%"
echo.
set "FFXVR_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%FFXVR_PS%" set "FFXVR_PS=powershell.exe"
"%FFXVR_PS%" -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\import-hands.ps1" "%FFXVR_OBJ%" -Name "%FFXVR_NAME%"
set "FFXVR_RC=%ERRORLEVEL%"
echo.
if "%FFXVR_RC%"=="0" (
    echo Done. In the game: F8 ^> Hands ^> hand model ^> rescan, then pick the new pack.
    echo Keep it private: never share or upload it.
)
pause
exit /b %FFXVR_RC%
