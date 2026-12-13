@echo off
rem Record an alt: a character with no gear files. GearSwap loads it on every job with empty sets.
rem   altchar.bat <Name>   (or run it and type the name)
setlocal EnableExtensions
cd /d "%~dp0"
call tools\win\findpy.bat
if errorlevel 1 goto :end
set "NAME=%~1"
if not "%NAME%"=="" goto :run
%PY% tools\char.py list
echo.
set /p "NAME=Alt's name: "
:run
%PY% tools\char.py alt "%NAME%"
:end
echo.
pause
