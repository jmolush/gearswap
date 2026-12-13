@echo off
rem Sets PY to a working Python 3 for the repo's .bat files. Exits with 1 (after saying how to install) if none.
set "PY="
py -3 --version >nul 2>nul && set "PY=py -3"
if not defined PY python --version >nul 2>nul && set "PY=python"
if defined PY exit /b 0
echo.
echo Python 3 was not found on this PC. Install it once, then run this again:
echo     winget install -e --id Python.Python.3.12
echo or download it from https://www.python.org/downloads/ and tick "Add python.exe to PATH".
exit /b 1
