#Requires -RunAsAdministrator
<#
.SYNOPSIS
    Cyber Space Infocom — All-in-One Post-Clone & Master Golden Image Toolkit (Windows)
.DESCRIPTION
    Native Windows GUI application (zero external dependencies) for IT admins:
    - Post-Clone Fix Mode: Resets duplicate IDs for AnyDesk, RustDesk, UltraViewer,
      TeamViewer, WSUS Client ID, Tailscale/ZeroTier, DHCP/DNS, and Computer Name.
    - Master Golden Image Prep Mode: Cleans machine-specific IDs & temp files and
      optionally runs official Microsoft Sysprep (/generalize /oobe /shutdown).
    - System Audit: Inspects current Hostname, IP, AnyDesk ID, RustDesk ID, etc.
    Uses strictly official vendor reset methods (no MAC or hardware spoofing).
#>

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$ErrorActionPreference = 'SilentlyContinue'
$Timestamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
$BackupRoot = Join-Path $env:ProgramData "CSI-PostClone-Backups\$Timestamp"

# ==============================================================================
# Core Utility Functions
# ==============================================================================

function Log-Msg {
    param([string]$Text, [string]$Level = 'INFO')
    $ts = Get-Date -Format 'HH:mm:ss'
    $prefix = switch ($Level) {
        'OK'   { '[OK]  ' }
        'WARN' { '[WARN]' }
        'ERR'  { '[ERR] ' }
        'HEAD' { '======' }
        default { '[INFO]' }
    }
    $line = "$ts $prefix $Text`r`n"
    if ($script:LogBox) {
        $script:LogBox.AppendText($line)
        $script:LogBox.SelectionStart = $script:LogBox.TextLength
        $script:LogBox.ScrollToCaret()
        [System.Windows.Forms.Application]::DoEvents()
    }
}

function Backup-And-Remove {
    param([string]$PathToRemove, [string]$Tag)
    if (Test-Path -LiteralPath $PathToRemove) {
        $destDir = Join-Path $BackupRoot $Tag
        New-Item -ItemType Directory -Path $destDir -Force | Out-Null
        Copy-Item -LiteralPath $PathToRemove -Destination $destDir -Recurse -Force
        Remove-Item -LiteralPath $PathToRemove -Recurse -Force
        Log-Msg "Backed up & removed: $PathToRemove" 'OK'
        return $true
    }
    return $false
}

function Stop-SvcAndProc {
    param([string[]]$Services, [string[]]$Processes)
    foreach ($svc in $Services) {
        $s = Get-Service -Name $svc
        if ($s -and $s.Status -ne 'Stopped') {
            Log-Msg "Stopping service: $svc"
            Stop-Service -Name $svc -Force
            Start-Sleep -Milliseconds 700
        }
    }
    foreach ($p in $Processes) {
        Get-Process -Name $p | Stop-Process -Force
    }
    Start-Sleep -Milliseconds 700
}

function Start-SvcSafe {
    param([string[]]$Services)
    foreach ($svc in $Services) {
        $s = Get-Service -Name $svc
        if ($s) {
            Log-Msg "Starting service: $svc"
            Start-Service -Name $svc
            Start-Sleep -Seconds 2
            return $true
        }
    }
    return $false
}

# ==============================================================================
# Individual Reset Modules
# ==============================================================================

function Invoke-ResetAnyDesk {
    param([bool]$RestartService = $true)
    Log-Msg "--- AnyDesk ID Reset ---" 'HEAD'
    $exe = @("$env:ProgramFiles\AnyDesk\AnyDesk.exe", "${env:ProgramFiles(x86)}\AnyDesk\AnyDesk.exe") |
           Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $exe -and -not (Test-Path "$env:ProgramData\AnyDesk")) {
        Log-Msg "AnyDesk not installed. Skipped." 'WARN'
        return
    }
    Stop-SvcAndProc -Services @('AnyDesk') -Processes @('AnyDesk')
    $ok = $false
    if (Backup-And-Remove "$env:ProgramData\AnyDesk\service.conf" "AnyDesk-ProgramData") { $ok = $true }
    Get-ChildItem "C:\Users" -Directory | ForEach-Object {
        $u = Join-Path $_.FullName "AppData\Roaming\AnyDesk\service.conf"
        if (Backup-And-Remove $u "AnyDesk-$($_.Name)") { $ok = $true }
    }
    if (-not $ok) { Log-Msg "No existing AnyDesk service.conf found." }
    if ($RestartService) {
        Start-SvcSafe -Services @('AnyDesk') | Out-Null
        if ($exe) {
            Start-Sleep -Seconds 2
            $newId = (& $exe --get-id 2>$null) -join ''
            if ($newId) { Log-Msg "New AnyDesk ID: $newId" 'OK' }
            else { Log-Msg "AnyDesk reset done. Open AnyDesk to verify new ID." 'OK' }
        }
    }
}

function Invoke-ResetRustDesk {
    param([bool]$RestartService = $true)
    Log-Msg "--- RustDesk ID Reset ---" 'HEAD'
    $exe = @("$env:ProgramFiles\RustDesk\rustdesk.exe", "${env:ProgramFiles(x86)}\RustDesk\rustdesk.exe") |
           Where-Object { Test-Path $_ } | Select-Object -First 1
    $svcDir = "$env:WINDIR\ServiceProfiles\LocalService\AppData\Roaming\RustDesk\config"
    if (-not $exe -and -not (Test-Path $svcDir)) {
        Log-Msg "RustDesk not installed. Skipped." 'WARN'
        return
    }
    Stop-SvcAndProc -Services @('RustDesk', 'RustDesk Service') -Processes @('rustdesk')
    $paths = @("$svcDir\RustDesk.toml")
    Get-ChildItem "C:\Users" -Directory | ForEach-Object {
        $paths += Join-Path $_.FullName "AppData\Roaming\RustDesk\config\RustDesk.toml"
    }
    $ok = $false
    foreach ($p in $paths) {
        if (Backup-And-Remove $p "RustDesk") {
            if ($RestartService) {
                $d = Split-Path $p -Parent
                if (Test-Path $d) {
                    @("id = '0'", "password = ''", "salt = ''") | Set-Content -LiteralPath $p -Encoding ASCII
                }
            }
            $ok = $true
        }
    }
    if (-not $ok) { Log-Msg "No existing RustDesk.toml found." }
    if ($RestartService) {
        Start-SvcSafe -Services @('RustDesk', 'RustDesk Service') | Out-Null
        if ($exe) {
            Start-Sleep -Seconds 2
            $newId = (& $exe --get-id 2>$null) -join ''
            if ($newId) { Log-Msg "New RustDesk ID: $newId" 'OK' }
            else { Log-Msg "RustDesk reset done. Open RustDesk to verify new ID." 'OK' }
        }
    }
}

function Invoke-ResetUltraViewer {
    param([bool]$RestartService = $true)
    Log-Msg "--- UltraViewer ID Reset ---" 'HEAD'
    $exe = @("${env:ProgramFiles(x86)}\UltraViewer\UltraViewer_Desktop.exe", "$env:ProgramFiles\UltraViewer\UltraViewer_Desktop.exe") |
           Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $exe) {
        Log-Msg "UltraViewer not installed. Skipped." 'WARN'
        return
    }
    Stop-SvcAndProc -Services @('UltraViewerService') -Processes @('UltraViewer_Desktop', 'UltraViewer_Service')
    $dirs = @("$env:ProgramData\UltraViewer", "$env:AppData\UltraViewer")
    Get-ChildItem "C:\Users" -Directory | ForEach-Object {
        $dirs += Join-Path $_.FullName "AppData\Roaming\UltraViewer"
    }
    foreach ($d in ($dirs | Select-Object -Unique)) {
        Backup-And-Remove $d "UltraViewer" | Out-Null
    }
    foreach ($rp in @('HKLM:\SOFTWARE\WOW6432Node\UltraViewer', 'HKLM:\SOFTWARE\UltraViewer', 'HKCU:\SOFTWARE\UltraViewer')) {
        if (Test-Path $rp) {
            Remove-ItemProperty -Path $rp -Name 'ID','UserID','YourID','PartnerID','ClientID' -ErrorAction SilentlyContinue
            Log-Msg "Cleared cached ID registry values in $rp" 'OK'
        }
    }
    if ($RestartService) {
        Start-SvcSafe -Services @('UltraViewerService') | Out-Null
    }
    Log-Msg "UltraViewer reset complete. (Tip: Also assign a unique Computer Name.)" 'OK'
}

function Invoke-ResetTeamViewer {
    param([bool]$RestartService = $true)
    Log-Msg "--- TeamViewer Cloned Config Reset ---" 'HEAD'
    $svc = Get-Service -Name 'TeamViewer'
    if (-not $svc -and -not (Test-Path "${env:ProgramFiles(x86)}\TeamViewer") -and -not (Test-Path "$env:ProgramFiles\TeamViewer")) {
        Log-Msg "TeamViewer not installed. Skipped." 'WARN'
        return
    }
    Stop-SvcAndProc -Services @('TeamViewer') -Processes @('TeamViewer', 'TeamViewer_Service', 'TeamViewer_Desktop')
    foreach ($rp in @('HKLM:\SOFTWARE\WOW6432Node\TeamViewer', 'HKLM:\SOFTWARE\TeamViewer', 'HKCU:\SOFTWARE\TeamViewer')) {
        if (Test-Path $rp) {
            Remove-ItemProperty -Path $rp -Name 'ClientID','ClientIC','MID','MIDv' -ErrorAction SilentlyContinue
            Log-Msg "Cleared cached ClientID properties in $rp" 'OK'
        }
    }
    $dirs = @("$env:ProgramData\TeamViewer")
    Get-ChildItem "C:\Users" -Directory | ForEach-Object {
        $dirs += Join-Path $_.FullName "AppData\Roaming\TeamViewer"
    }
    foreach ($d in ($dirs | Select-Object -Unique)) {
        Backup-And-Remove $d "TeamViewer" | Out-Null
    }
    if ($RestartService) {
        Start-SvcSafe -Services @('TeamViewer') | Out-Null
    }
    Log-Msg "TeamViewer config reset complete." 'OK'
}

function Invoke-ResetWSUS {
    Log-Msg "--- WSUS / Windows Update Client ID Reset ---" 'HEAD'
    Stop-SvcAndProc -Services @('wuauserv', 'bits') -Processes @()
    $wuKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate'
    if (Test-Path $wuKey) {
        Remove-ItemProperty -Path $wuKey -Name 'SusClientId','SusClientIdValidation','AccountDomainSid','PingID' -ErrorAction SilentlyContinue
        Log-Msg "Removed duplicate SusClientId & PingID from registry." 'OK'
    }
    Start-SvcSafe -Services @('bits', 'wuauserv') | Out-Null
    Log-Msg "Windows Update service restarted." 'OK'
}

function Invoke-ResetVPN {
    param([bool]$RestartService = $true)
    Log-Msg "--- VPN / Mesh Identity Reset (Tailscale & ZeroTier) ---" 'HEAD'
    $anyFound = $false

    # Tailscale
    $tsExe = @("$env:ProgramFiles\Tailscale\tailscale.exe", "$env:ProgramFiles\Tailscale IPN\tailscale.exe") |
             Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($tsExe) {
        $anyFound = $true
        Log-Msg "Logging out Tailscale node identity..."
        & $tsExe logout 2>$null | Out-Null
        Log-Msg "Tailscale logged out cleanly (ready for fresh login)." 'OK'
    }

    # ZeroTier
    $ztDir = "$env:ProgramData\ZeroTier\One"
    if (Test-Path $ztDir) {
        $anyFound = $true
        Stop-SvcAndProc -Services @('ZeroTierOneService') -Processes @('zerotier_desktop_ui')
        Backup-And-Remove "$ztDir\identity.secret" "ZeroTier" | Out-Null
        Backup-And-Remove "$ztDir\identity.public" "ZeroTier" | Out-Null
        if ($RestartService) {
            Start-SvcSafe -Services @('ZeroTierOneService') | Out-Null
        }
        Log-Msg "ZeroTier identity reset (new Node ID will be generated)." 'OK'
    }

    if (-not $anyFound) {
        Log-Msg "Neither Tailscale nor ZeroTier found. Skipped." 'WARN'
    }
}

function Invoke-ResetNetwork {
    Log-Msg "--- Network DHCP & DNS Refresh ---" 'HEAD'
    ipconfig /flushdns | Out-Null
    ipconfig /release | Out-Null
    Start-Sleep -Seconds 1
    ipconfig /renew | Out-Null
    Log-Msg "Flushed DNS cache and renewed DHCP IP lease." 'OK'
}

function Invoke-ClearCredentials {
    Log-Msg "--- Clearing Saved Generic Windows Credentials ---" 'HEAD'
    $targets = cmdkey /list | Select-String "Target:" | ForEach-Object { ($_ -replace '.*Target:\s*', '').Trim() }
    $count = 0
    foreach ($t in $targets) {
        if ($t) {
            cmdkey /delete:$t | Out-Null
            $count++
        }
    }
    Log-Msg "Cleared $count stored Credential Manager entries." 'OK'
}

function Invoke-CleanTempForImage {
    Log-Msg "--- Cleaning Temp & Update Cache for Golden Image ---" 'HEAD'
    Remove-Item "$env:TEMP\*" -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item "$env:WINDIR\Temp\*" -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item "$env:WINDIR\SoftwareDistribution\Download\*" -Recurse -Force -ErrorAction SilentlyContinue
    Log-Msg "Cleaned user temp, Windows temp, and SoftwareDistribution download cache." 'OK'
}

function Invoke-SystemAudit {
    Log-Msg "================ SYSTEM IDENTITY AUDIT ================" 'HEAD'
    Log-Msg "Computer Name : $env:COMPUTERNAME"
    $ips = (Get-NetIPAddress -AddressFamily IPv4 | Where-Object { $_.InterfaceAlias -notmatch 'Loopback' -and $_.IPAddress -notlike '169.254*' }).IPAddress -join ', '
    Log-Msg "IPv4 Address  : $(if ($ips) { $ips } else { 'None' })"
    $mg = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Cryptography' -Name MachineGuid).MachineGuid
    Log-Msg "MachineGuid   : $mg"
    $sus = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate' -Name SusClientId).SusClientId
    Log-Msg "WSUS ClientId : $(if ($sus) { $sus } else { 'Not set' })"

    $ad = @("$env:ProgramFiles\AnyDesk\AnyDesk.exe", "${env:ProgramFiles(x86)}\AnyDesk\AnyDesk.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($ad) { Log-Msg "AnyDesk ID    : $((& $ad --get-id 2>$null) -join '')" } else { Log-Msg "AnyDesk       : Not installed" }

    $rd = @("$env:ProgramFiles\RustDesk\rustdesk.exe", "${env:ProgramFiles(x86)}\RustDesk\rustdesk.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($rd) { Log-Msg "RustDesk ID   : $((& $rd --get-id 2>$null) -join '')" } else { Log-Msg "RustDesk      : Not installed" }

    $uv = @("${env:ProgramFiles(x86)}\UltraViewer\UltraViewer_Desktop.exe", "$env:ProgramFiles\UltraViewer\UltraViewer_Desktop.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
    Log-Msg "UltraViewer   : $(if ($uv) { 'Installed' } else { 'Not installed' })"

    $tv = Get-Service -Name 'TeamViewer'
    Log-Msg "TeamViewer    : $(if ($tv) { $tv.Status } else { 'Not installed' })"
    Log-Msg "=======================================================" 'HEAD'
}

# ==============================================================================
# Build Native Windows GUI
# ==============================================================================

$form = New-Object System.Windows.Forms.Form
$form.Text = "Cyber Space Infocom — Post-Clone & Golden Image Toolkit"
$form.Size = New-Object System.Drawing.Size(760, 670)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.BackColor = [System.Drawing.Color]::FromArgb(245, 247, 250)
$form.Font = New-Object System.Drawing.Font('Segoe UI', 9.5)

# Top Header Banner
$header = New-Object System.Windows.Forms.Panel
$header.Dock = 'Top'
$header.Height = 68
$header.BackColor = [System.Drawing.Color]::FromArgb(15, 76, 42)
$form.Controls.Add($header)

$lblTitle = New-Object System.Windows.Forms.Label
$lblTitle.Text = "CSI Post-Clone & Master Golden Image Toolkit"
$lblTitle.ForeColor = [System.Drawing.Color]::White
$lblTitle.Font = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
$lblTitle.AutoSize = $true
$lblTitle.Location = New-Object System.Drawing.Point(18, 12)
$header.Controls.Add($lblTitle)

$lblSub = New-Object System.Windows.Forms.Label
$lblSub.Text = "Cyber Space Infocom  |  PC: $env:COMPUTERNAME  |  Official Config Resets (Auto-Backup Enabled)"
$lblSub.ForeColor = [System.Drawing.Color]::FromArgb(200, 240, 215)
$lblSub.Font = New-Object System.Drawing.Font('Segoe UI', 8.5)
$lblSub.AutoSize = $true
$lblSub.Location = New-Object System.Drawing.Point(20, 42)
$header.Controls.Add($lblSub)

# Tabs
$tabs = New-Object System.Windows.Forms.TabControl
$tabs.Location = New-Object System.Drawing.Point(16, 80)
$tabs.Size = New-Object System.Drawing.Size(712, 315)
$form.Controls.Add($tabs)

# --- TAB 1: Post-Clone Fix ---
$tabPost = New-Object System.Windows.Forms.TabPage
$tabPost.Text = "  1. Post-Clone Fix (Cloned PC)  "
$tabPost.BackColor = [System.Drawing.Color]::White
$tabs.TabPages.Add($tabPost)

$grpRemote = New-Object System.Windows.Forms.GroupBox
$grpRemote.Text = "Remote Support Client IDs"
$grpRemote.Location = New-Object System.Drawing.Point(14, 12)
$grpRemote.Size = New-Object System.Drawing.Size(325, 165)
$tabPost.Controls.Add($grpRemote)

$chkAnyDesk     = New-Object System.Windows.Forms.CheckBox; $chkAnyDesk.Text = "AnyDesk (Reset service.conf, keep favorites)"; $chkAnyDesk.Checked = $true; $chkAnyDesk.Location = '14,28'; $chkAnyDesk.Size = '300,24'; $grpRemote.Controls.Add($chkAnyDesk)
$chkRustDesk    = New-Object System.Windows.Forms.CheckBox; $chkRustDesk.Text = "RustDesk (Reset RustDesk.toml, keep relay)"; $chkRustDesk.Checked = $true; $chkRustDesk.Location = '14,58'; $chkRustDesk.Size = '300,24'; $grpRemote.Controls.Add($chkRustDesk)
$chkUltraViewer = New-Object System.Windows.Forms.CheckBox; $chkUltraViewer.Text = "UltraViewer (Clear cached ID & config)"; $chkUltraViewer.Checked = $true; $chkUltraViewer.Location = '14,88'; $chkUltraViewer.Size = '300,24'; $grpRemote.Controls.Add($chkUltraViewer)
$chkTeamViewer  = New-Object System.Windows.Forms.CheckBox; $chkTeamViewer.Text = "TeamViewer (Clear cloned ClientID config)"; $chkTeamViewer.Checked = $true; $chkTeamViewer.Location = '14,118'; $chkTeamViewer.Size = '300,24'; $grpRemote.Controls.Add($chkTeamViewer)

$grpSystem = New-Object System.Windows.Forms.GroupBox
$grpSystem.Text = "Windows System & Network IDs"
$grpSystem.Location = New-Object System.Drawing.Point(354, 12)
$grpSystem.Size = New-Object System.Drawing.Size(335, 165)
$tabPost.Controls.Add($grpSystem)

$chkWSUS    = New-Object System.Windows.Forms.CheckBox; $chkWSUS.Text = "WSUS / Windows Update ID (SusClientId)"; $chkWSUS.Checked = $true; $chkWSUS.Location = '14,28'; $chkWSUS.Size = '310,24'; $grpSystem.Controls.Add($chkWSUS)
$chkVPN     = New-Object System.Windows.Forms.CheckBox; $chkVPN.Text = "VPN Identity (Tailscale / ZeroTier)"; $chkVPN.Checked = $true; $chkVPN.Location = '14,58'; $chkVPN.Size = '310,24'; $grpSystem.Controls.Add($chkVPN)
$chkNetwork = New-Object System.Windows.Forms.CheckBox; $chkNetwork.Text = "Refresh DHCP IP & Flush DNS Cache"; $chkNetwork.Checked = $true; $chkNetwork.Location = '14,88'; $chkNetwork.Size = '310,24'; $grpSystem.Controls.Add($chkNetwork)
$chkCreds   = New-Object System.Windows.Forms.CheckBox; $chkCreds.Text = "Clear Saved Windows Credentials (Optional)"; $chkCreds.Checked = $false; $chkCreds.Location = '14,118'; $chkCreds.Size = '310,24'; $grpSystem.Controls.Add($chkCreds)

# Rename PC Row
$lblRename = New-Object System.Windows.Forms.Label
$lblRename.Text = "New Computer Name (optional, max 15 chars):"
$lblRename.AutoSize = $true
$lblRename.Location = New-Object System.Drawing.Point(16, 194)
$tabPost.Controls.Add($lblRename)

$txtHost = New-Object System.Windows.Forms.TextBox
$txtHost.Text = $env:COMPUTERNAME
$txtHost.Location = New-Object System.Drawing.Point(300, 190)
$txtHost.Size = New-Object System.Drawing.Size(210, 25)
$tabPost.Controls.Add($txtHost)

$chkReboot = New-Object System.Windows.Forms.CheckBox
$chkReboot.Text = "Auto-restart if renamed"
$chkReboot.Location = New-Object System.Drawing.Point(522, 192)
$chkReboot.AutoSize = $true
$tabPost.Controls.Add($chkReboot)

# Action Buttons on Tab 1
$btnRunPost = New-Object System.Windows.Forms.Button
$btnRunPost.Text = "Run Selected Post-Clone Resets"
$btnRunPost.BackColor = [System.Drawing.Color]::FromArgb(21, 128, 61)
$btnRunPost.ForeColor = [System.Drawing.Color]::White
$btnRunPost.FlatStyle = 'Flat'
$btnRunPost.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
$btnRunPost.Location = New-Object System.Drawing.Point(16, 232)
$btnRunPost.Size = New-Object System.Drawing.Size(325, 38)
$tabPost.Controls.Add($btnRunPost)

$btnAudit = New-Object System.Windows.Forms.Button
$btnAudit.Text = "Check Current PC IDs (Audit)"
$btnAudit.BackColor = [System.Drawing.Color]::FromArgb(30, 64, 175)
$btnAudit.ForeColor = [System.Drawing.Color]::White
$btnAudit.FlatStyle = 'Flat'
$btnAudit.Font = New-Object System.Drawing.Font('Segoe UI', 9.5, [System.Drawing.FontStyle]::Bold)
$btnAudit.Location = New-Object System.Drawing.Point(354, 232)
$btnAudit.Size = New-Object System.Drawing.Size(335, 38)
$tabPost.Controls.Add($btnAudit)

# --- TAB 2: Master Golden Image Prep (Pre-Clone) ---
$tabGolden = New-Object System.Windows.Forms.TabPage
$tabGolden.Text = "  2. Master Golden Image Prep (Pre-Clone)  "
$tabGolden.BackColor = [System.Drawing.Color]::White
$tabs.TabPages.Add($tabGolden)

$lblGoldenInfo = New-Object System.Windows.Forms.Label
$lblGoldenInfo.Text = "Run this BEFORE capturing your Master Golden Image (Acronis / Macrium / Clonezilla).`r`n`r`nIt cleans all remote desktop IDs (AnyDesk, RustDesk, UltraViewer, TeamViewer), resets WSUS Client ID, logs out Tailscale/ZeroTier, clears temp/update caches, and can launch official Microsoft Sysprep (/generalize /oobe /shutdown) so every cloned PC gets a 100% unique Windows SID, MachineGuid, and Client IDs automatically on first boot."
$lblGoldenInfo.Location = New-Object System.Drawing.Point(18, 16)
$lblGoldenInfo.Size = New-Object System.Drawing.Size(665, 105)
$tabGolden.Controls.Add($lblGoldenInfo)

$chkGoldenCreds = New-Object System.Windows.Forms.CheckBox
$chkGoldenCreds.Text = "Also clear Saved Windows Credentials (Recommended for master images)"
$chkGoldenCreds.Checked = $true
$chkGoldenCreds.Location = New-Object System.Drawing.Point(18, 130)
$chkGoldenCreds.Size = New-Object System.Drawing.Size(550, 24)
$tabGolden.Controls.Add($chkGoldenCreds)

$chkGoldenSysprep = New-Object System.Windows.Forms.CheckBox
$chkGoldenSysprep.Text = "Run Microsoft Sysprep (/generalize /oobe /shutdown) immediately after cleanup"
$chkGoldenSysprep.Checked = $false
$chkGoldenSysprep.Location = New-Object System.Drawing.Point(18, 160)
$chkGoldenSysprep.Size = New-Object System.Drawing.Size(580, 24)
$chkGoldenSysprep.ForeColor = [System.Drawing.Color]::DarkRed
$tabGolden.Controls.Add($chkGoldenSysprep)

$btnRunGolden = New-Object System.Windows.Forms.Button
$btnRunGolden.Text = "Prepare Master Golden Image Now"
$btnRunGolden.BackColor = [System.Drawing.Color]::FromArgb(180, 83, 9)
$btnRunGolden.ForeColor = [System.Drawing.Color]::White
$btnRunGolden.FlatStyle = 'Flat'
$btnRunGolden.Font = New-Object System.Drawing.Font('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
$btnRunGolden.Location = New-Object System.Drawing.Point(18, 205)
$btnRunGolden.Size = New-Object System.Drawing.Size(340, 42)
$tabGolden.Controls.Add($btnRunGolden)

# Output Log Box
$lblLog = New-Object System.Windows.Forms.Label
$lblLog.Text = "Live Activity Log:"
$lblLog.AutoSize = $true
$lblLog.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
$lblLog.Location = New-Object System.Drawing.Point(16, 404)
$form.Controls.Add($lblLog)

$script:LogBox = New-Object System.Windows.Forms.TextBox
$script:LogBox.Multiline = $true
$script:LogBox.ReadOnly = $true
$script:LogBox.ScrollBars = 'Vertical'
$script:LogBox.Font = New-Object System.Drawing.Font('Consolas', 9)
$script:LogBox.BackColor = [System.Drawing.Color]::FromArgb(15, 23, 42)
$script:LogBox.ForeColor = [System.Drawing.Color]::FromArgb(226, 232, 240)
$script:LogBox.Location = New-Object System.Drawing.Point(16, 426)
$script:LogBox.Size = New-Object System.Drawing.Size(712, 185)
$form.Controls.Add($script:LogBox)

# ==============================================================================
# Button Event Handlers
# ==============================================================================

$btnAudit.Add_Click({
    $btnAudit.Enabled = $false
    Invoke-SystemAudit
    $btnAudit.Enabled = $true
})

$btnRunPost.Add_Click({
    $btnRunPost.Enabled = $false
    $btnRunGolden.Enabled = $false
    Log-Msg "Starting Post-Clone Reset (Backups: $BackupRoot)" 'HEAD'

    if ($chkAnyDesk.Checked)     { Invoke-ResetAnyDesk -RestartService $true }
    if ($chkRustDesk.Checked)    { Invoke-ResetRustDesk -RestartService $true }
    if ($chkUltraViewer.Checked) { Invoke-ResetUltraViewer -RestartService $true }
    if ($chkTeamViewer.Checked)  { Invoke-ResetTeamViewer -RestartService $true }
    if ($chkWSUS.Checked)        { Invoke-ResetWSUS }
    if ($chkVPN.Checked)         { Invoke-ResetVPN -RestartService $true }
    if ($chkNetwork.Checked)     { Invoke-ResetNetwork }
    if ($chkCreds.Checked)       { Invoke-ClearCredentials }

    $newName = $txtHost.Text.Trim()
    $renamed = $false
    if ($newName -and $newName -ne $env:COMPUTERNAME) {
        if ($newName.Length -le 15 -and $newName -match '^[a-zA-Z0-9-]+$') {
            Rename-Computer -NewName $newName -Force
            Log-Msg "Computer renamed from '$env:COMPUTERNAME' to '$newName'. Restart required." 'OK'
            $renamed = $true
        } else {
            Log-Msg "Invalid computer name '$newName' (use letters, digits, hyphens; max 15 chars)." 'ERR'
        }
    }

    Log-Msg "All selected post-clone tasks completed!" 'OK'
    $btnRunPost.Enabled = $true
    $btnRunGolden.Enabled = $true

    if ($renamed -and $chkReboot.Checked) {
        [System.Windows.Forms.MessageBox]::Show("Post-clone reset complete! Computer will restart in 10 seconds to apply the new name.", "CSI Toolkit", 'OK', 'Information') | Out-Null
        shutdown /r /t 10
    } else {
        [System.Windows.Forms.MessageBox]::Show("Post-clone reset completed! Check the activity log for new IDs and backup path.", "CSI Toolkit", 'OK', 'Information') | Out-Null
    }
})

$btnRunGolden.Add_Click({
    $msg = "Prepare this PC as a Master Golden Image?`r`n`r`nThis will stop & wipe remote desktop IDs, WSUS ID, VPN identities, and temp files."
    if ($chkGoldenSysprep.Checked) {
        $msg += "`r`n`r`nWARNING: Sysprep (/generalize /oobe /shutdown) will generalize Windows and SHUT DOWN this PC automatically!"
    }
    $confirm = [System.Windows.Forms.MessageBox]::Show($msg, "Confirm Golden Image Prep", 'YesNo', 'Warning')
    if ($confirm -ne 'Yes') { return }

    $btnRunPost.Enabled = $false
    $btnRunGolden.Enabled = $false
    Log-Msg "Starting Master Golden Image Pre-Clone Cleanup..." 'HEAD'

    Invoke-ResetAnyDesk -RestartService $false
    Invoke-ResetRustDesk -RestartService $false
    Invoke-ResetUltraViewer -RestartService $false
    Invoke-ResetTeamViewer -RestartService $false
    Invoke-ResetWSUS
    Invoke-ResetVPN -RestartService $false
    if ($chkGoldenCreds.Checked) { Invoke-ClearCredentials }
    Invoke-CleanTempForImage

    Log-Msg "Golden Image pre-clone cleanup finished!" 'OK'

    if ($chkGoldenSysprep.Checked) {
        $sysprep = "$env:WINDIR\System32\Sysprep\sysprep.exe"
        if (Test-Path $sysprep) {
            Log-Msg "Launching Microsoft Sysprep (/generalize /oobe /shutdown)..." 'WARN'
            Start-Process -FilePath $sysprep -ArgumentList "/generalize /oobe /shutdown"
        } else {
            Log-Msg "Sysprep.exe not found at $sysprep" 'ERR'
        }
    } else {
        [System.Windows.Forms.MessageBox]::Show("Master Golden Image cleanup complete! You can now shut down and capture your image (or run Sysprep).", "CSI Toolkit", 'OK', 'Information') | Out-Null
    }

    $btnRunPost.Enabled = $true
    $btnRunGolden.Enabled = $true
})

Log-Msg "CSI Post-Clone & Golden Image Toolkit ready. Select options above and click Run."
[void]$form.ShowDialog()
