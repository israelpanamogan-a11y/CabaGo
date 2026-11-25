@echo off
REM Double-click friendly wrapper: one command starts backend + app.
REM Frees ports 8000/8080 first, so "address already in use" cannot happen.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0run-dev.ps1" %*
if errorlevel 1 pause
