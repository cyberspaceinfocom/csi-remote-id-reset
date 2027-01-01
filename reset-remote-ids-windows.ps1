#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Post-Clone Remote Desktop Client ID Reset Utility (Windows)
    Supports: AnyDesk, RustDesk, UltraViewer, TeamViewer

.DESCRIPTION
    Resets duplicated client IDs on cloned Windows PCs using each vendor's
    official configuration/service reset method (no MAC or hardware spoofing).
    Automatically backs up replaced configuration files before clearing them.

.EXAMPLE
    .\reset-remote-ids-windows.ps1
    Launches interactive menu.

.EXAMPLE
    .\reset-remote-ids-windows.ps1 -All
    Non-interactive reset for all installed clients.

.EXAMPLE
    .\reset-remote-ids-windows.ps1 -AnyDesk -RustDesk
    Non-interactive reset for AnyDesk and RustDesk only.
#>

[CmdletBinding()]
param(
    [switch]$AnyDesk,
    [switch]$RustDesk,
    [switch]$UltraViewer,
    [switch]$TeamViewer,
    [switch]$All,
    [string]$NewComputerName
)

$ErrorActionPreference = 'SilentlyContinue'
$Timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$BackupRoot = Join-Path $env:ProgramData "RemoteIDReset-Backups\$Timestamp"

function Write-Header {
    Write-Host "==============================================================" -ForegroundColor Cyan
    Write-Host "   Post-Clone Remote Support ID Reset Tool (Windows)" -ForegroundColor Cyan
    Write-Host "   AnyDesk | RustDesk | UltraViewer | TeamViewer" -ForegroundColor DarkCyan
    Write-Host "==============================================================" -ForegroundColor Cyan
    Write-Host "Computer Name : $env:COMPUTERNAME"
    Write-Host "Backup Folder : $BackupRoot"
    Write-Host ""
}

function Backup-And-RemoveFile {
    param([string]$FilePath, [string]$Tag)
    if (Test-Path -LiteralPath $FilePath) {
        $destDir = Join-Path $BackupRoot $Tag
        New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        Copy-Item -LiteralPath $FilePath -Destination $destDir -Force
        Remove-Item -LiteralPath $FilePath -Force
        Write-Host "  [OK] Backed up & removed: $FilePath" -ForegroundColor Green
        return $true
    }
    return $false
}

function Stop-ServiceSafe {
    param([string[]]$ServiceNames, [string[]]$ProcessNames)
    foreach ($svc in $ServiceNames) {
        $s = Get-Service -Name $svc
        if ($s -and $s.Status -ne 'Stopped') {
            Write-Host "  Stopping service: $svc..." -ForegroundColor Yellow
            Stop-Service -Name $svc -Force
            Start-Sleep -Seconds 1
        }
    }
    foreach ($proc in $ProcessNames) {
        Get-Process -Name $proc | Stop-Process -Force
    }
    Start-Sleep -Seconds 1
}

function Start-ServiceSafe {
    param([string[]]$ServiceNames)
    foreach ($svc in $ServiceNames) {
        $s = Get-Service -Name $svc
        if ($s) {
            Write-Host "  Starting service: $svc..." -ForegroundColor Yellow
            Start-Service -Name $svc
            Start-Sleep -Seconds 2
            return $true
        }
    }
    return $false
}

function Reset-AnyDesk {
    Write-Host "`n--- Resetting AnyDesk ID ---" -ForegroundColor Cyan
    $anydeskExe = @(
        "$env:ProgramFiles\AnyDesk\AnyDesk.exe",
        "${env:ProgramFiles(x86)}\AnyDesk\AnyDesk.exe"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1

    if (-not $anydeskExe -and -not (Test-Path "$env:ProgramData\AnyDesk")) {
        Write-Host "  [SKIP] AnyDesk does not appear to be installed." -ForegroundColor DarkGray
        return
    }

    Stop-ServiceSafe -ServiceNames @('AnyDesk') -ProcessNames @('AnyDesk')

    $removed = $false
    # Official AnyDesk method: remove service.conf (keeps user.conf / favorites intact)
    if (Backup-And-RemoveFile "$env:ProgramData\AnyDesk\service.conf" "AnyDesk-ProgramData") { $removed = $true }
    Get-ChildItem "C:\Users" -Directory | ForEach-Object {
        $uConf = Join-Path $_.FullName "AppData\Roaming\AnyDesk\service.conf"
        if (Backup-And-RemoveFile $uConf "AnyDesk-$($_.Name)") { $removed = $true }
    }

    if (-not $removed) {
        Write-Host "  [INFO] No existing AnyDesk service.conf found." -ForegroundColor Yellow
    }

    Start-ServiceSafe -ServiceNames @('AnyDesk') | Out-Null

    if ($anydeskExe) {
        Start-Sleep -Seconds 3
        $newId = (& $anydeskExe --get-id 2>$null) -join ''
        if ($newId) {
            Write-Host "  [NEW ID] AnyDesk ID: $newId" -ForegroundColor Green
        } else {
            Write-Host "  [DONE] AnyDesk reset complete. Open AnyDesk to see the new ID." -ForegroundColor Green
        }
    }
}

function Reset-RustDesk {
    Write-Host "`n--- Resetting RustDesk ID ---" -ForegroundColor Cyan
    $rustdeskExe = @(
        "$env:ProgramFiles\RustDesk\rustdesk.exe",
        "${env:ProgramFiles(x86)}\RustDesk\rustdesk.exe"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1

    $svcConfigDir = "$env:WINDIR\ServiceProfiles\LocalService\AppData\Roaming\RustDesk\config"
    if (-not $rustdeskExe -and -not (Test-Path $svcConfigDir)) {
        Write-Host "  [SKIP] RustDesk does not appear to be installed." -ForegroundColor DarkGray
        return
    }

    Stop-ServiceSafe -ServiceNames @('RustDesk', 'RustDesk Service') -ProcessNames @('rustdesk')

    # Official RustDesk method: reset RustDesk.toml (keeps RustDesk2.toml relay/server config intact)
    $tomlPaths = @("$svcConfigDir\RustDesk.toml")
    Get-ChildItem "C:\Users" -Directory | ForEach-Object {
        $tomlPaths += Join-Path $_.FullName "AppData\Roaming\RustDesk\config\RustDesk.toml"
    }

    $removed = $false
    foreach ($p in $tomlPaths) {
        if (Backup-And-RemoveFile $p "RustDesk") {
            $dir = Split-Path $p -Parent
            if (Test-Path $dir) {
                @(
                    "id = '0'"
                    "password = ''"
                    "salt = ''"
                ) | Set-Content -LiteralPath $p -Encoding ASCII
            }
            $removed = $true
        }
    }

    if (-not $removed) {
        Write-Host "  [INFO] No existing RustDesk.toml found." -ForegroundColor Yellow
    }

    Start-ServiceSafe -ServiceNames @('RustDesk', 'RustDesk Service') | Out-Null

    if ($rustdeskExe) {
        Start-Sleep -Seconds 3
        $newId = (& $rustdeskExe --get-id 2>$null) -join ''
        if ($newId) {
            Write-Host "  [NEW ID] RustDesk ID: $newId" -ForegroundColor Green
        } else {
            Write-Host "  [DONE] RustDesk reset complete. Open RustDesk to see the new ID." -ForegroundColor Green
        }
    }
}

function Reset-UltraViewer {
    Write-Host "`n--- Resetting UltraViewer ID ---" -ForegroundColor Cyan
    $uvExe = @(
        "${env:ProgramFiles(x86)}\UltraViewer\UltraViewer_Desktop.exe",
        "$env:ProgramFiles\UltraViewer\UltraViewer_Desktop.exe"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1

    if (-not $uvExe) {
        Write-Host "  [SKIP] UltraViewer does not appear to be installed." -ForegroundColor DarkGray
        return
    }

    Stop-ServiceSafe -ServiceNames @('UltraViewerService') -ProcessNames @('UltraViewer_Desktop', 'UltraViewer_Service')

    $uvDirs = @(
        "$env:ProgramData\UltraViewer",
        "$env:AppData\UltraViewer"
    )
    Get-ChildItem "C:\Users" -Directory | ForEach-Object {
        $uvDirs += Join-Path $_.FullName "AppData\Roaming\UltraViewer"
    }

    foreach ($d in ($uvDirs | Select-Object -Unique)) {
        if (Test-Path $d) {
            $destDir = Join-Path $BackupRoot "UltraViewer"
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
            Copy-Item -Path $d -Destination $destDir -Recurse -Force
            Remove-Item -Path $d -Recurse -Force
            Write-Host "  [OK] Backed up & cleared: $d" -ForegroundColor Green
        }
    }

    $regPaths = @(
        'HKLM:\SOFTWARE\WOW6432Node\UltraViewer',
        'HKLM:\SOFTWARE\UltraViewer',
        'HKCU:\SOFTWARE\UltraViewer'
    )
    foreach ($rp in $regPaths) {
        if (Test-Path $rp) {
            Remove-ItemProperty -Path $rp -Name 'ID','UserID','YourID','PartnerID','ClientID' -ErrorAction SilentlyContinue
            Write-Host "  [OK] Cleared cached ID properties in: $rp" -ForegroundColor Green
        }
    }

    Start-ServiceSafe -ServiceNames @('UltraViewerService') | Out-Null
    Write-Host "  [DONE] UltraViewer config cleared." -ForegroundColor Green
    Write-Host "  [TIP] UltraViewer also uses Computer Name. If two cloned PCs still have the same name," -ForegroundColor Yellow
    Write-Host "        rename this PC (Settings -> System -> About -> Rename this PC) and reboot." -ForegroundColor Yellow
}

function Reset-TeamViewer {
    Write-Host "`n--- Resetting TeamViewer Cloned Config ---" -ForegroundColor Cyan
    $tvSvc = Get-Service -Name 'TeamViewer'
    $tvInstalled = $tvSvc -or (Test-Path "${env:ProgramFiles(x86)}\TeamViewer") -or (Test-Path "$env:ProgramFiles\TeamViewer")

    if (-not $tvInstalled) {
        Write-Host "  [SKIP] TeamViewer does not appear to be installed." -ForegroundColor DarkGray
        return
    }

    Stop-ServiceSafe -ServiceNames @('TeamViewer') -ProcessNames @('TeamViewer', 'TeamViewer_Service', 'TeamViewer_Desktop')

    # Official post-clone cleanup: clear cached ClientID registry values & local app data
    $tvRegPaths = @(
        'HKLM:\SOFTWARE\WOW6432Node\TeamViewer',
        'HKLM:\SOFTWARE\TeamViewer',
        'HKCU:\SOFTWARE\TeamViewer'
    )
    foreach ($rp in $tvRegPaths) {
        if (Test-Path $rp) {
            Remove-ItemProperty -Path $rp -Name 'ClientID','ClientIC','MID','MIDv' -ErrorAction SilentlyContinue
            Write-Host "  [OK] Cleared cached ClientID properties in: $rp" -ForegroundColor Green
        }
    }

    $tvDataDirs = @("$env:ProgramData\TeamViewer")
    Get-ChildItem "C:\Users" -Directory | ForEach-Object {
        $tvDataDirs += Join-Path $_.FullName "AppData\Roaming\TeamViewer"
    }
    foreach ($d in ($tvDataDirs | Select-Object -Unique)) {
        if (Test-Path $d) {
            $destDir = Join-Path $BackupRoot "TeamViewer"
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
            Copy-Item -Path $d -Destination $destDir -Recurse -Force
            Remove-Item -Path $d -Recurse -Force
            Write-Host "  [OK] Backed up & cleared: $d" -ForegroundColor Green
        }
    }

    Start-ServiceSafe -ServiceNames @('TeamViewer') | Out-Null
    Write-Host "  [DONE] TeamViewer cached config reset & service restarted." -ForegroundColor Green
    Write-Host "  [NOTE] On cloned PCs with distinct physical hardware, TeamViewer generates a new ID." -ForegroundColor Yellow
    Write-Host "         For future master images, run Windows Sysprep (/generalize) before cloning." -ForegroundColor Yellow
}

function Prompt-RenamePC {
    $ans = Read-Host "`nDo you also want to give this cloned PC a unique Computer Name? (Y/N)"
    if ($ans -match '^[Yy]$') {
        $newName = Read-Host "Enter new Computer Name (letters, numbers, hyphens; max 15 chars)"
        if ($newName -and $newName.Length -le 15) {
            Rename-Computer -NewName $newName -Force
            Write-Host "  [OK] Computer renamed to '$newName'. Please restart Windows to apply." -ForegroundColor Green
        } else {
            Write-Host "  [!] Invalid computer name skipped." -ForegroundColor Red
        }
    }
}

$hasCliFlags = $AnyDesk -or $RustDesk -or $UltraViewer -or $TeamViewer -or $All -or (-not [string]::IsNullOrWhiteSpace($NewComputerName))

if ($hasCliFlags) {
    Write-Header
    if ($All -or $AnyDesk)     { Reset-AnyDesk }
    if ($All -or $RustDesk)    { Reset-RustDesk }
    if ($All -or $UltraViewer) { Reset-UltraViewer }
    if ($All -or $TeamViewer)  { Reset-TeamViewer }
    if (-not [string]::IsNullOrWhiteSpace($NewComputerName)) {
        if ($NewComputerName.Length -le 15) {
            Rename-Computer -NewName $NewComputerName -Force
            Write-Host "`n  [OK] Computer renamed to '$NewComputerName'. Please restart Windows to apply." -ForegroundColor Green
        } else {
            Write-Host "`n  [!] Computer name '$NewComputerName' exceeds 15 characters; skipped." -ForegroundColor Red
        }
    }
} else {
    Clear-Host
    Write-Header
    Write-Host "Select what to reset:"
    Write-Host "  [1] AnyDesk"
    Write-Host "  [2] RustDesk"
    Write-Host "  [3] UltraViewer"
    Write-Host "  [4] TeamViewer"
    Write-Host "  [5] ALL Installed (AnyDesk + RustDesk + UltraViewer + TeamViewer)"
    Write-Host "  [0] Exit"
    Write-Host ""
    $choice = Read-Host "Enter choice (0-5)"

    switch ($choice) {
        '1' { Reset-AnyDesk }
        '2' { Reset-RustDesk }
        '3' { Reset-UltraViewer; Prompt-RenamePC }
        '4' { Reset-TeamViewer }
        '5' {
            Reset-AnyDesk
            Reset-RustDesk
            Reset-UltraViewer
            Reset-TeamViewer
            Prompt-RenamePC
        }
        '0' { exit 0 }
        default { Write-Host "Invalid choice." -ForegroundColor Red }
    }
}

Write-Host "`nFinished! Backups (if any) saved in: $BackupRoot" -ForegroundColor Cyan
