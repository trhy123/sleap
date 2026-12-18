@echo off
setlocal
set "SLEAP_MOD=1"
if exist "%~dp0.venv\cache-dir.txt" set /p "SLEAP_MOD_CACHE="<"%~dp0.venv\cache-dir.txt"
set "PYTHONUTF8=1"
set "PYTHONNOUSERSITE=1"
set "PATH=%~dp0.venv\Scripts;%PATH%"
"%~dp0.venv\Scripts\python.exe" -m sleap.cli label --no-usage-data %*
if errorlevel 1 pause
