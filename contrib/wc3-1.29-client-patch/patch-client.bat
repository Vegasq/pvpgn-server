@echo off
REM Warcraft III 1.29.2 client patcher for PvPGN.
REM
REM Usage:
REM   - Drop "Warcraft III.exe" onto this .bat to patch it in place
REM     (output written next to the input as "Warcraft III - PvPGN.exe").
REM   - Or copy this folder into your WC3 install folder and double-click.
REM
REM Drives PowerShell under the hood. Tested on Windows 10 / 11. The
REM PowerShell script (patch-client.ps1) does the actual work — read it
REM if you want to know exactly what bytes are being changed.

setlocal

REM Path of THIS .bat (so we can find patch-client.ps1 next to it)
set "SCRIPT_DIR=%~dp0"

REM Drag-and-drop: %1 is the dropped file. Otherwise, default to the
REM current working directory's "Warcraft III.exe".
if "%~1"=="" (
    set "INPUT=Warcraft III.exe"
) else (
    set "INPUT=%~1"
)

echo Patching: "%INPUT%"
echo.

powershell -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT_DIR%patch-client.ps1" -In "%INPUT%"
set "RC=%ERRORLEVEL%"

echo.
if "%RC%"=="0" (
    echo Done.
) else (
    echo Patcher exited with code %RC%. See messages above.
)

REM Pause so a double-clicked window doesn't vanish before the user reads
REM the output.
echo.
pause
endlocal
exit /b %RC%
