@echo off
rem Rename a character (folder, file names and any mention inside its files).
rem   renamechar.bat               asks
rem   renamechar.bat <Old> <New>
setlocal EnableExtensions
cd /d "%~dp0"
call tools\win\findpy.bat
if errorlevel 1 goto :end
set "OLD=%~1"
set "NEW=%~2"
if not "%OLD%"=="" goto :run
%PY% tools\char.py list
echo.
set /p "OLD=Character to rename: "
set /p "NEW=New name: "
:run
%PY% tools\char.py rename "%OLD%" "%NEW%"
:end
echo.
pause
