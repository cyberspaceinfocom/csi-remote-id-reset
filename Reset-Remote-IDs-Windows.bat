@echo off
title Remote Desktop Cloned-PC ID Reset Tool (Windows)
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [!] Requesting Administrator privileges...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -ArgumentList '%*' -Verb RunAs"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0reset-remote-ids-windows.ps1" %*
if "%~1"=="" pause
