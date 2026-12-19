@echo off
rem Superbike 2001 - Windows 10/11 fix.
rem Drag your Superbike 2001 game folder (or SBK2001.exe) onto this file,
rem or put this folder inside the game folder and double-click it.
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0fix\install.ps1" -GameDir "%~1"
echo.
pause
