@echo off
rem GearSwapX deploy for this PC: update from GitHub, show what would change, ask, then deploy every character.
rem The GearSwap folder for this PC is remembered in deploy-target.txt next to this file (not committed).
setlocal EnableExtensions
cd /d "%~dp0"
title GearSwapX deploy
call tools\win\findpy.bat
if errorlevel 1 goto :end

set "GS="
if exist deploy-target.txt set /p GS=<deploy-target.txt
if defined GS goto :have_gs
if exist "C:\Program Files (x86)\Windower\addons\GearSwap\gearswap.lua" set "GS=C:\Program Files (x86)\Windower\addons\GearSwap"
if defined GS goto :remember
if exist "E:\_CLAUDE\FFXI\Windower\addons\GearSwap\gearswap.lua" set "GS=E:\_CLAUDE\FFXI\Windower\addons\GearSwap"
if defined GS goto :remember
set /p "GS=Path to your Windower\addons\GearSwap folder: "
:remember
>deploy-target.txt echo %GS%
echo Deploying to %GS%
echo (saved in deploy-target.txt; delete that file to choose another folder)
:have_gs
if not exist "%GS%\gearswap.lua" goto :bad_gs

where git >nul 2>nul
if errorlevel 1 goto :nogit
echo.
echo Updating from GitHub...
git pull --ff-only
if errorlevel 1 goto :pullfail
goto :dryrun
:nogit
echo.
echo git is not installed, so this folder was not updated from GitHub; deploying the files as they are.
echo To install git: winget install -e --id Git.Git

:dryrun
echo.
%PY% tools\deploy.py "%GS%"
if errorlevel 1 goto :end
echo.
choice /C YN /M "Deploy these changes now"
if errorlevel 2 goto :cancel
%PY% tools\deploy.py "%GS%" --apply --prune
if errorlevel 1 goto :end
echo.
echo Done. In game, on each character: //gs reload
echo To undo: %PY% tools\deploy.py "%GS%" --restore .deploy-backups\^<time^>.zip
goto :end

:bad_gs
echo.
echo "%GS%" is not a GearSwap folder (no gearswap.lua in it).
echo Delete deploy-target.txt and run this again to choose the folder.
goto :end
:pullfail
echo.
echo git pull did not complete (see above), so nothing was deployed.
echo If you edited files in this folder, commit or undo them first.
goto :end
:cancel
echo Nothing deployed.
:end
echo.
pause
