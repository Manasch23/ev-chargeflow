@echo off
setlocal
cd /d "%~dp0"
"backend\.venv\Scripts\python.exe" tools\local_project.py start
if errorlevel 1 (
  pause
  exit /b 1
)
start "" "http://127.0.0.1:5173/"
