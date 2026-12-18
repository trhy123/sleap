@echo off
setlocal
set "SLEAP_MOD=1"
set "PYTHONUTF8=1"
set "PYTHONNOUSERSITE=1"
set "PATH=%~dp0.venv\Scripts;%PATH%"
"%~dp0.venv\Scripts\python.exe" -m sleap.cli label --no-usage-data %*
if errorlevel 1 pause
