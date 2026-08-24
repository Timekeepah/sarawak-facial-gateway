@echo off
setlocal
cd /d "%~dp0"
"kiosk\service\.venv\Scripts\python.exe" scripts\run_demo.py
pause
