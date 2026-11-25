# CabaGo dev launcher
#
# Starts the FastAPI backend and the Flutter web app, replacing any stale
# instance already holding the ports. Use this instead of starting the two
# servers by hand - it removes the "WinError 10013 / 10048: address already
# in use" failures, which only ever mean an old server is still alive.
#
#   .\run-dev.ps1
#   .\run-dev.ps1 -ApiPort 8001 -WebPort 8081
#
# Each server gets its own PowerShell window so its log stays visible.

param(
    [int]$ApiPort = 8000,
    [int]$WebPort = 8080
)

$ErrorActionPreference = "Continue"
$root = $PSScriptRoot

function Free-Port {
    param([int]$Port)
    $connections = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
    if (-not $connections) {
        Write-Host "  port $Port is free"
        return
    }
    foreach ($owner in ($connections | Select-Object -ExpandProperty OwningProcess -Unique)) {
        Write-Host "  port $Port busy - stopping PID $owner"
        taskkill /PID $owner /T /F 2>&1 | Out-Null
    }
    Start-Sleep -Seconds 2
}

Write-Host "CabaGo dev launcher"
Write-Host "Freeing ports:"
Free-Port $ApiPort
Free-Port $WebPort

if (-not (Test-Path "$root\backend\.venv\Scripts\python.exe")) {
    Write-Host "ERROR: backend virtualenv missing at backend\.venv" -ForegroundColor Red
    exit 1
}

Write-Host "Starting backend on port $ApiPort..."
Start-Process -FilePath "powershell.exe" `
    -ArgumentList "-NoExit", "-Command", "cd '$root\backend'; .\.venv\Scripts\python.exe run.py --port $ApiPort" `
    -WindowStyle Normal

# Give uvicorn time to import the app and bind before the app polls it.
Start-Sleep -Seconds 6

Write-Host "Starting Flutter web app on port $WebPort..."
Start-Process -FilePath "powershell.exe" `
    -ArgumentList "-NoExit", "-Command", "cd '$root\frontend'; flutter run -d chrome --web-port $WebPort" `
    -WindowStyle Normal

Write-Host ""
Write-Host "Two windows opened: backend (keep it open) and app."
Write-Host "  API : http://localhost:$ApiPort/api/v1/health"
Write-Host "  App : http://localhost:$WebPort"
Write-Host ""
Write-Host "Log in with admin01 / Admin12345, then press 'Use this code' on the code screen."
