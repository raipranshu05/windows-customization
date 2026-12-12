<#
.SYNOPSIS
  windows-customization.2027 - one-shot "Obsidian" setup for Windows 11.

.DESCRIPTION
  Applies a dark, minimal, premium look and a cleaner, faster workflow.
  Everything is per-user (HKCU) - no admin needed, and Windows security
  (Defender, UAC, SmartScreen, Firewall, updates) is NEVER touched.

  A backup of every registry key it changes is written to .\backups\<timestamp>\
  first. Undo with:  .\Restore-Customization.ps1

.PARAMETER InstallApps
  Also install the companion apps with winget (PowerToys, AutoHotkey,
  Oh My Posh, PowerShell 7, TranslucentTB). Each comes from the official
  winget source and you'll see each install happen.

.PARAMETER SkipLook / SkipTaskbar / SkipExplorer / SkipTerminal / SkipHotkeys
  Leave out a section.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Install-Customization.ps1 -InstallApps
#>
[CmdletBinding()]
param(
    [switch]$InstallApps,
    [switch]$ClassicContextMenu,
    [switch]$CleanDesktop,
    [switch]$AutoHideTaskbar,
    [switch]$SkipLook,
    [switch]$SkipTaskbar,
    [switch]$SkipExplorer,
    [switch]$SkipTerminal,
    [switch]$SkipHotkeys
)
$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot

function Write-Step($t) { Write-Host "`n  >> $t" -ForegroundColor Cyan }
function Write-Ok($t)   { Write-Host "     + $t" -ForegroundColor DarkGray }
function Write-Warn2($t){ Write-Host "     ! $t" -ForegroundColor Yellow }

$script:Changes = New-Object System.Collections.ArrayList
function Set-Reg {
    param([string]$Path, [string]$Name, $Value, [string]$Type = 'DWord')
    try {
        # remember the previous state once, so Restore can put it back exactly
        if (-not ($script:Changes | Where-Object { $_.Path -eq $Path -and $_.Name -eq $Name })) {
            $old = $null; $kind = $null; $existed = $false
            if (Test-Path $Path) {
                $key = Get-Item $Path
                if ($key.GetValueNames() -contains $Name) {
                    $existed = $true
                    $old  = $key.GetValue($Name, $null, 'DoNotExpandEnvironmentNames')
                    $kind = $key.GetValueKind($Name).ToString()
                }
            }
            [void]$script:Changes.Add([pscustomobject]@{ Path = $Path; Name = $Name; Existed = $existed; Old = $old; Kind = $kind })
        }
        if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
        New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Type -Force | Out-Null
        Write-Ok "$Name = $Value"
    } catch {
        Write-Warn2 "Could not set $Name (Windows may protect it on this build): $($_.Exception.Message)"
    }
}

Write-Host ""
Write-Host "  windows-customization.2027  //  Obsidian" -ForegroundColor White
Write-Host "  ----------------------------------------" -ForegroundColor DarkGray

# ---------------------------------------------------------------- backup
Write-Step "Backing up current settings"
$stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
$backup = Join-Path $Root "backups\$stamp"
New-Item -ItemType Directory -Force $backup | Out-Null
$keys = @(
    'HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize',
    'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced',
    'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent',
    'HKCU\Software\Microsoft\Windows\DWM',
    'HKCU\Software\Microsoft\Windows\CurrentVersion\Search',
    'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager',
    'HKCU\Software\Policies\Microsoft\Windows\Explorer',
    'HKCU\Control Panel\Desktop'
)
$i = 0
foreach ($k in $keys) {
    $i++
    & reg.exe export $k (Join-Path $backup ("{0:D2}.reg" -f $i)) /y 2>$null | Out-Null
}
$wp = (Get-ItemProperty 'HKCU:\Control Panel\Desktop').WallPaper
Set-Content -Path (Join-Path $backup 'wallpaper.txt') -Value $wp -Encoding UTF8
if (Test-Path $PROFILE) { Copy-Item $PROFILE (Join-Path $backup 'PowerShell_profile.ps1') }
Write-Ok "Saved to $backup"

# ---------------------------------------------------------------- apps
if ($InstallApps) {
    Write-Step "Installing companion apps (winget)"
    $apps = @(
        @{ Id = 'Microsoft.PowerToys';        Why = 'Command Palette launcher, FancyZones window layouts, Keyboard Manager' },
        @{ Id = 'AutoHotkey.AutoHotkey';      Why = 'Runs the custom hotkeys in hotkeys\Obsidian.ahk' },
        @{ Id = 'JanDeDobbeleer.OhMyPosh';    Why = 'Premium terminal prompt' },
        @{ Id = 'Microsoft.PowerShell';       Why = 'PowerShell 7' },
        @{ Id = 'CharlesMilette.TranslucentTB'; Why = 'Fully transparent / acrylic taskbar' },
        @{ Id = 'Microsoft.DotNet.DesktopRuntime.9'; Why = 'Runtime that Lively needs (asks for admin once)' },
        @{ Id = 'rocksdanister.LivelyWallpaper'; Why = 'Runs the live animated wallpaper (pauses itself when an app is full screen)' }
    )
    foreach ($a in $apps) {
        Write-Host "     - $($a.Id)  ($($a.Why))" -ForegroundColor Gray
        & winget install --id $a.Id -e --source winget --accept-package-agreements --accept-source-agreements --silent
    }
    # make freshly installed tools visible to this session
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
    $omp = Get-Command oh-my-posh -ErrorAction SilentlyContinue
    if ($omp) {
        Write-Ok "Installing CaskaydiaCove Nerd Font (icons for the prompt)"
        & $omp.Source font install CascadiaCode   # installs per-user when not elevated
    }
}

# ---------------------------------------------------------------- look & feel
if (-not $SkipLook) {
    Write-Step "Look & feel: dark mode, transparency, accent"
    $pers = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
    Set-Reg $pers AppsUseLightTheme 0
    Set-Reg $pers SystemUsesLightTheme 0
    Set-Reg $pers EnableTransparency 1
    Set-Reg $pers ColorPrevalence 0          # minimal: no accent on Start/taskbar
    $dwm = 'HKCU:\Software\Microsoft\Windows\DWM'
    Set-Reg $dwm ColorPrevalence 0           # no coloured title bars
    # Accent: muted indigo #6366F1 (stored as ABGR)
    Set-Reg $dwm AccentColor 0xFFF16663
    Set-Reg $dwm ColorizationColor 0xC46366F1
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent' AccentColorMenu 0xFFF16663
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Accent' StartColorMenu  0xFFC94C4F

    Write-Step "Wallpapers"
    $wpDir = Join-Path ([Environment]::GetFolderPath('MyPictures')) 'Wallpapers.2027'
    New-Item -ItemType Directory -Force $wpDir | Out-Null
    Copy-Item (Join-Path $Root 'wallpapers\*.png') $wpDir -Force
    $desk = Join-Path $wpDir 'desktop-obsidian-aurora.png'
    $lock = Join-Path $wpDir 'lockscreen-obsidian-horizon.png'

    Set-Reg 'HKCU:\Control Panel\Desktop' WallpaperStyle '10' 'String'   # Fill
    Set-Reg 'HKCU:\Control Panel\Desktop' TileWallpaper '0' 'String'
    Set-Reg 'HKCU:\Control Panel\Desktop' MenuShowDelay '120' 'String'   # snappier menus (default 400 ms)
    Set-Reg 'HKCU:\Control Panel\Desktop' JPEGImportQuality 100          # no wallpaper re-compression
    if (-not ('Wp2027' -as [type])) {
        Add-Type -Name Wp2027 -Namespace '' -MemberDefinition '[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int SystemParametersInfo(int a, int b, string c, int d);'
    }
    [void][Wp2027]::SystemParametersInfo(0x0014, 0, $desk, 0x03)
    Write-Ok "Desktop wallpaper set"

    # Lock screen via the WinRT API (works on Home, no admin)
    try {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime
        $null = [Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
        $null = [Windows.System.UserProfile.LockScreen, Windows.System.UserProfile, ContentType = WindowsRuntime]
        $asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
            $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
            $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
        $asTaskAction = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
            $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and
            $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' })[0]
        $op   = [Windows.Storage.StorageFile]::GetFileFromPathAsync($lock)
        $task = $asTask.MakeGenericMethod([Windows.Storage.StorageFile]).Invoke($null, @($op))
        $task.Wait()
        $asTaskAction.Invoke($null, @([Windows.System.UserProfile.LockScreen]::SetImageFileAsync($task.Result))).Wait()
        Write-Ok "Lock screen wallpaper set"
    } catch {
        Write-Warn2 "Lock screen could not be set automatically. Set it in Settings > Personalization > Lock screen > Picture: $lock"
    }
    # Live wallpaper (Lively). The static PNG above stays as the fallback.
    $liveSrc = Join-Path $Root 'live-wallpaper\obsidian-aurora'
    $liveDst = Join-Path $wpDir 'live\obsidian-aurora'
    New-Item -ItemType Directory -Force $liveDst | Out-Null
    Copy-Item (Join-Path $liveSrc '*') $liveDst -Recurse -Force
    $liveZip = Join-Path $wpDir 'obsidian-aurora-live.zip'
    if (Test-Path $liveZip) { Remove-Item $liveZip -Force }
    Compress-Archive -Path (Join-Path $liveDst '*') -DestinationPath $liveZip
    # Lively 2.x takes commands on Lively.exe itself (older builds shipped livelycu.exe)
    $livelyExe = @("$env:LOCALAPPDATA\Programs\Lively Wallpaper\Lively.exe", "$env:ProgramFiles\Lively Wallpaper\Lively.exe") |
                 Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($livelyExe) {
        if (-not (Get-Process Lively -ErrorAction SilentlyContinue)) {
            Start-Process $livelyExe; Start-Sleep -Seconds 10
        }
        # setwp only loads folders inside Lively's own library, so install it there first
        $libDst = Join-Path $env:LOCALAPPDATA 'Lively Wallpaper\Library\wallpapers\obsidian-aurora-2027'
        New-Item -ItemType Directory -Force $libDst | Out-Null
        Copy-Item (Join-Path $liveSrc '*') $libDst -Recurse -Force
        & $livelyExe setwp --file $libDst
        Write-Ok "Live wallpaper running in Lively (right-click it in Lively > Customise for speed, glow, clock, your name)"
    } else {
        Write-Warn2 "Lively not found. Install it (-InstallApps), then drag $liveZip into the Lively window."
    }

    # cleaner lock screen: no tips / fun facts overlay
    $cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    Set-Reg $cdm RotatingLockScreenEnabled 0
    Set-Reg $cdm RotatingLockScreenOverlayEnabled 0
    Set-Reg $cdm 'SubscribedContent-338387Enabled' 0
}

# ---------------------------------------------------------------- taskbar & start
if (-not $SkipTaskbar) {
    Write-Step "Taskbar & Start: declutter, no ads"
    $adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    Set-Reg $adv TaskbarAl 1                 # centred icons
    Set-Reg $adv ShowTaskViewButton 0
    Set-Reg $adv TaskbarDa 0                 # widgets
    Set-Reg $adv TaskbarMn 0                 # chat
    Set-Reg $adv ShowCopilotButton 0
    Set-Reg $adv Start_IrisRecommendations 0 # tips/recommendations in Start
    Set-Reg $adv Start_AccountNotifications 0
    Set-Reg $adv Start_TrackDocs 1           # keep recent files (useful)
    Set-Reg $adv Start_Layout 1              # more pins, fewer recommendations
    Set-Reg $adv TaskbarSn 1                 # snap layouts on
    Set-Reg "$adv\TaskbarDeveloperSettings" TaskbarEndTask 1   # right-click > End task
    Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' SearchboxTaskbarMode 1  # search icon only
    Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' DisableSearchBoxSuggestions 1  # no web/Bing results in Start search

    if ($AutoHideTaskbar) {
        $sr = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3'
        $bytes = [byte[]](Get-ItemProperty $sr -Name Settings).Settings
        $bytes[8] = 0x03                     # 0x03 = auto-hide, 0x02 = always shown
        Set-Reg $sr Settings $bytes 'Binary'
        $script:ApplyAutoHide = $true        # newer builds ignore the registry; applied live after Explorer restarts
    }
    if ($CleanDesktop) {
        Set-Reg $adv HideIcons 1             # desktop icons hidden; right-click desktop > View to show again
    }

    $cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
    foreach ($n in 'SystemPaneSuggestionsEnabled', 'SilentInstalledAppsEnabled', 'SoftLandingEnabled',
                   'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled',
                   'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled') {
        Set-Reg $cdm $n 0
    }
}

# ---------------------------------------------------------------- explorer
if (-not $SkipExplorer) {
    Write-Step "File Explorer"
    $adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    Set-Reg $adv HideFileExt 0               # show .ext
    Set-Reg $adv Hidden 1                    # show hidden files
    Set-Reg $adv LaunchTo 1                  # open to This PC
    Set-Reg $adv ShowSyncProviderNotifications 0  # no OneDrive ads in Explorer
    if ($ClassicContextMenu) {
        $ctx = 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32'
        if (-not (Test-Path $ctx)) { New-Item -Path $ctx -Force | Out-Null }
        Set-ItemProperty -Path $ctx -Name '(default)' -Value ''
        Write-Ok "Classic (full) right-click menu enabled"
    }
}

# ---------------------------------------------------------------- terminal
if (-not $SkipTerminal) {
    Write-Step "Windows Terminal theme + PowerShell profile"
    & (Join-Path $Root 'terminal\Install-Terminal.ps1')
}

# ---------------------------------------------------------------- hotkeys
if (-not $SkipHotkeys) {
    Write-Step "Hotkeys (AutoHotkey)"
    $ahkScript = Join-Path $Root 'hotkeys\Obsidian.ahk'
    $startup   = [Environment]::GetFolderPath('Startup')
    $lnkPath   = Join-Path $startup 'Obsidian Hotkeys.lnk'
    $ahkExe = @(
        "$env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe",
        "$env:LOCALAPPDATA\Programs\AutoHotkey\v2\AutoHotkey64.exe"
    ) | Where-Object { Test-Path $_ } | Select-Object -First 1
    if ($ahkExe) {
        $sh  = New-Object -ComObject WScript.Shell
        $lnk = $sh.CreateShortcut($lnkPath)
        $lnk.TargetPath = $ahkExe
        $lnk.Arguments  = "`"$ahkScript`""
        $lnk.WorkingDirectory = Split-Path $ahkScript
        $lnk.Save()
        Start-Process $ahkExe "`"$ahkScript`""
        Write-Ok "Hotkeys running and set to start with Windows (Win+Shift+/ shows the cheat sheet)"
    } else {
        Write-Warn2 "AutoHotkey v2 not found. Re-run with -InstallApps, or install it, then run this again."
    }
}

$script:Changes | ConvertTo-Json -Depth 3 | Set-Content (Join-Path $backup 'changes.json') -Encoding UTF8

# ---------------------------------------------------------------- refresh
Write-Step "Restarting Explorer to apply"
Stop-Process -Name explorer -Force
Start-Sleep -Seconds 2
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer }
Start-Sleep -Seconds 3
& (Join-Path $Root 'tools\Set-TaskbarAutoHide.ps1') -On:([bool]$script:ApplyAutoHide) -RefreshOnly:(-not $script:ApplyAutoHide)

Write-Host "`n  Done. Some changes (accent, Start) fully apply after sign-out/in." -ForegroundColor Green
Write-Host "  Undo any time:  .\Restore-Customization.ps1`n" -ForegroundColor DarkGray
