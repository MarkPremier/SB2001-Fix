@echo off
rem Superbike 2001 - Windows 10/11 fix: undo.
rem Drag your Superbike 2001 game folder onto this file.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0fix\uninstall.ps1" -GameDir "%~1"
echo.
pause
