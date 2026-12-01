@echo off
setlocal
cd /d "%~dp0"
if not exist "backend\.venv\Scripts\python.exe" (
  python -m venv backend\.venv
  if errorlevel 1 goto failed
)
"backend\.venv\Scripts\python.exe" -m pip install --disable-pip-version-check -r backend\requirements.txt
if errorlevel 1 goto failed
"backend\.venv\Scripts\python.exe" tools\local_project.py setup
if errorlevel 1 goto failed
echo Setup complete. Use Start.cmd to run the project.
pause
exit /b 0
:failed
echo Setup stopped. No automatic reset will be attempted.
pause
exit /b 1
