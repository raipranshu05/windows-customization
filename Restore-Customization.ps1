<#
.SYNOPSIS
  Undo windows-customization.2027: puts every setting back the way it was.

.PARAMETER Backup
  A folder under .\backups. Defaults to the OLDEST one (your original state).

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File .\Restore-Customization.ps1
#>
param([string]$Backup)
$ErrorActionPreference = 'Stop'
$Root = $PSScriptRoot

if (-not $Backup) {
    $Backup = Get-ChildItem (Join-Path $Root 'backups') -Directory -ErrorAction SilentlyContinue |
              Sort-Object Name | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $Backup -or -not (Test-Path $Backup)) { throw "No backup found in $Root\backups" }
Write-Host "Restoring from $Backup" -ForegroundColor Cyan

# 1. registry values, exactly as they were
$changesFile = Join-Path $Backup 'changes.json'
if (Test-Path $changesFile) {
    # assign first: Windows PowerShell 5 emits the parsed JSON array as ONE pipeline object
    $all = Get-Content $changesFile -Raw | ConvertFrom-Json
    foreach ($c in $all) {
        try {
            if ($c.Existed) {
                $kind = [Microsoft.Win32.RegistryValueKind]$c.Kind
                $val = $c.Old
                if ($kind -eq 'DWord') { $val = [int]$val }
                if ($kind -eq 'QWord') { $val = [long]$val }
                if ($kind -eq 'Binary') { $val = [byte[]]@($val) }
                New-ItemProperty -Path $c.Path -Name $c.Name -Value $val -PropertyType $kind -Force | Out-Null
            } elseif (Test-Path $c.Path) {
                Remove-ItemProperty -Path $c.Path -Name $c.Name -ErrorAction SilentlyContinue
            }
            Write-Host "  restored $($c.Name)" -ForegroundColor DarkGray
        } catch { Write-Host "  ! $($c.Name): $($_.Exception.Message)" -ForegroundColor Yellow }
    }
}

# 2. classic context menu toggle
Remove-Item 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}' -Recurse -Force -ErrorAction SilentlyContinue

# 3. wallpaper
$wpFile = Join-Path $Backup 'wallpaper.txt'
if (Test-Path $wpFile) {
    $wp = (Get-Content $wpFile -Raw).Trim()
    if ($wp -and (Test-Path $wp)) {
        Add-Type -Name WpR -Namespace '' -MemberDefinition '[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int SystemParametersInfo(int a, int b, string c, int d);' -ErrorAction SilentlyContinue
        [void][WpR]::SystemParametersInfo(0x0014, 0, $wp, 0x03)
        Write-Host "  wallpaper restored" -ForegroundColor DarkGray
    }
}

# live wallpaper: close it in Lively (Lively itself stays installed)
$livelyExe = @("$env:LOCALAPPDATA\Programs\Lively Wallpaper\Lively.exe", "$env:ProgramFiles\Lively Wallpaper\Lively.exe") |
    Where-Object { Test-Path $_ } | Select-Object -First 1
if ($livelyExe -and (Get-Process Lively -ErrorAction SilentlyContinue)) {
    & $livelyExe closewp --monitor -1; Write-Host "  live wallpaper closed" -ForegroundColor DarkGray
}

# 4. PowerShell profile + terminal theme + hotkeys
$prof = Join-Path $Backup 'PowerShell_profile.ps1'
if (Test-Path $prof) { Copy-Item $prof $PROFILE -Force }
elseif (Test-Path $PROFILE) {
    $text = Get-Content $PROFILE -Raw
    $text = [regex]::Replace($text, '(?s)# >>> windows-customization\.2027 >>>.*?# <<< windows-customization\.2027 <<<\r?\n?', '')
    Set-Content $PROFILE $text -Encoding UTF8
}
$p7 = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell\Microsoft.PowerShell_profile.ps1'
if (Test-Path $p7) {
    $t = Get-Content $p7 -Raw
    $t = [regex]::Replace($t, '(?s)# >>> windows-customization\.2027 >>>.*?# <<< windows-customization\.2027 <<<\r?\n?', '')
    Set-Content $p7 $t -Encoding UTF8
}
Remove-Item "$env:LOCALAPPDATA\Microsoft\Windows Terminal\Fragments\Obsidian2027" -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item (Join-Path ([Environment]::GetFolderPath('Startup')) 'Obsidian Hotkeys.lnk') -Force -ErrorAction SilentlyContinue
Get-CimInstance Win32_Process -Filter "Name like 'AutoHotkey%'" |
    Where-Object { $_.CommandLine -like '*Obsidian.ahk*' } |
    ForEach-Object { Stop-Process -Id $_.ProcessId -Force }

Write-Host "Lock screen: pick your old picture in Settings > Personalization > Lock screen." -ForegroundColor Gray
Stop-Process -Name explorer -Force
Start-Sleep -Seconds 2
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer }
Start-Sleep -Seconds 3
$sr = [byte[]](Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3' -Name Settings).Settings
& (Join-Path $Root 'tools\Set-TaskbarAutoHide.ps1') -On:($sr[8] -eq 3)
Write-Host "Restored. Sign out and in to finish." -ForegroundColor Green
