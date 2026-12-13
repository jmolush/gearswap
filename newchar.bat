@echo off
rem New character from an existing one: copies its gear files under the new name (src\chars\<Name>).
rem   newchar.bat                      asks for everything
rem   newchar.bat <Name> <From> [JOBS] eg newchar.bat Alacrious Regelinda COR,SCH
setlocal EnableExtensions
cd /d "%~dp0"
call tools\win\findpy.bat
if errorlevel 1 goto :end
set "NAME=%~1"
set "FROM=%~2"
set "JOBS=%~3"
if not "%NAME%"=="" goto :run
%PY% tools\char.py list
echo.
set /p "NAME=New character name: "
set /p "FROM=Copy gear from which character: "
set /p "JOBS=Only these jobs, eg COR,SCH (Enter for every job): "
:run
if "%JOBS%"=="" goto :alljobs
%PY% tools\char.py new "%NAME%" --from "%FROM%" --jobs "%JOBS%"
goto :end
:alljobs
%PY% tools\char.py new "%NAME%" --from "%FROM%"
:end
echo.
pause
