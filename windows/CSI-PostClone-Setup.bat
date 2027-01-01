@echo off
title Cyber Space Infocom - Post-Clone & Golden Image Toolkit (Windows)
net session >nul 2>&1
if %errorlevel% neq 0 (
    echo [!] Requesting Administrator privileges...
    powershell -NoProfile -Command "Start-Process -FilePath '%~f0' -Verb RunAs"
    exit /b
)
powershell -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0CSI-PostClone-Toolkit.ps1"
