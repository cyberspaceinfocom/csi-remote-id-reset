@echo off
setlocal
title Build Standalone CSI-PostClone-Toolkit.exe
set "SCRIPT_DIR=%~dp0"
set "OUT_DIR=%SCRIPT_DIR%..\dist"
if not exist "%OUT_DIR%" mkdir "%OUT_DIR%"

set "CSC=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if not exist "%CSC%" set "CSC=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"

if not exist "%CSC%" (
    echo [ERROR] Microsoft .NET Framework csc.exe not found.
    pause
    exit /b 1
)

echo Compiling standalone CSI-PostClone-Toolkit.exe (with embedded GUI & UAC Admin manifest)...
"%CSC%" /nologo /target:winexe /optimize+ ^
  /win32manifest:"%SCRIPT_DIR%app.manifest" ^
  /resource:"%SCRIPT_DIR%CSI-PostClone-Toolkit.ps1",CSI-PostClone-Toolkit.ps1 ^
  /reference:System.Windows.Forms.dll ^
  /out:"%OUT_DIR%\CSI-PostClone-Toolkit-1.0.0.exe" ^
  "%SCRIPT_DIR%CSI-PostClone-Launcher.cs"

if %errorlevel% neq 0 (
    echo [ERROR] Compilation failed.
    pause
    exit /b 1
)

echo.
echo [SUCCESS] Standalone Windows EXE built:
echo   %OUT_DIR%\CSI-PostClone-Toolkit-1.0.0.exe
echo.
pause
