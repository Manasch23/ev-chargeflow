@echo off
setlocal
cd /d "%~dp0"
"backend\.venv\Scripts\python.exe" tools\local_project.py sql
pause
