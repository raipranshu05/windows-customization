<#
  Installs the Obsidian look for Windows Terminal (acrylic, colour scheme,
  font) as a settings *fragment* - your own settings.json is not edited -
  and adds a marked block to your PowerShell profile (prompt, predictions,
  handy aliases). Re-running replaces the block instead of duplicating it.
#>
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot

# ---------- Windows Terminal fragment
$fragDir = Join-Path $env:LOCALAPPDATA 'Microsoft\Windows Terminal\Fragments\Obsidian2027'
New-Item -ItemType Directory -Force $fragDir | Out-Null
$haveNerd = (Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Windows\Fonts", "$env:WINDIR\Fonts" -Filter 'Caskaydia*' -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0
$font = if ($haveNerd) { 'CaskaydiaCove Nerd Font' } else { 'Cascadia Mono' }

$fragment = [ordered]@{
    schemes  = @(
        [ordered]@{
            name = 'Obsidian'
            background = '#0B0C12'; foreground = '#D8DAF0'
            cursorColor = '#A5B4FC'; selectionBackground = '#2E3160'
            black = '#1A1B26'; red = '#FB7185'; green = '#5EEAD4'; yellow = '#FCD34D'
            blue = '#818CF8'; purple = '#C4B5FD'; cyan = '#67E8F9'; white = '#C9CBE0'
            brightBlack = '#4B5063'; brightRed = '#FDA4AF'; brightGreen = '#99F6E4'; brightYellow = '#FDE68A'
            brightBlue = '#A5B4FC'; brightPurple = '#DDD6FE'; brightCyan = '#A5F3FC'; brightWhite = '#F4F5FF'
        }
    )
    profiles = @(
        # restyle the built-in Windows PowerShell and PowerShell 7 profiles
        [ordered]@{ updates = '{61c54bbd-c2c6-5271-96e7-009a87ff44bf}'; colorScheme = 'Obsidian'; opacity = 82; useAcrylic = $true; font = @{ face = $font; size = 11 }; padding = '14, 12'; cursorShape = 'bar' },
        [ordered]@{ updates = '{574e775e-4f2a-5b96-ac1e-a2962a402336}'; colorScheme = 'Obsidian'; opacity = 82; useAcrylic = $true; font = @{ face = $font; size = 11 }; padding = '14, 12'; cursorShape = 'bar' },
        [ordered]@{ updates = '{0caa0dad-35be-5f56-a8ff-afceeeaa6101}'; colorScheme = 'Obsidian'; opacity = 82; useAcrylic = $true; font = @{ face = $font; size = 11 }; padding = '14, 12'; cursorShape = 'bar' }
    )
}
$fragment | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $fragDir 'obsidian.json') -Encoding UTF8
Write-Host "     + Terminal fragment installed (font: $font). Open Terminal to see it." -ForegroundColor DarkGray

# ---------- PowerShell profile block
$theme = Join-Path $here 'obsidian.omp.json'
$block = @"
# >>> windows-customization.2027 >>>
# Managed by windows-customization.2027 - re-run the installer to update.
if (Get-Command oh-my-posh -ErrorAction SilentlyContinue) {
    oh-my-posh init powershell --config '$theme' | Invoke-Expression
}
if (Get-Module -ListAvailable PSReadLine) {
    Import-Module PSReadLine
    try { Set-PSReadLineOption -PredictionSource History -PredictionViewStyle ListView } catch {}
    Set-PSReadLineOption -HistorySearchCursorMovesToEnd -BellStyle None
    Set-PSReadLineKeyHandler -Key UpArrow   -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
    Set-PSReadLineKeyHandler -Key Tab       -Function MenuComplete
}
function ..   { Set-Location .. }
function ...  { Set-Location ..\.. }
function ll   { Get-ChildItem -Force @args }
function desk { Set-Location ([Environment]::GetFolderPath('Desktop')) }
function which(`$name) { (Get-Command `$name -ErrorAction SilentlyContinue).Source }
function touch(`$file) { if (Test-Path `$file) { (Get-Item `$file).LastWriteTime = Get-Date } else { New-Item -ItemType File `$file | Out-Null } }
function mkcd(`$dir) { New-Item -ItemType Directory -Force `$dir | Out-Null; Set-Location `$dir }
function myip { (Invoke-RestMethod -Uri 'https://api.ipify.org?format=json' -TimeoutSec 5).ip }
function hotkeys { Start-Process (Join-Path '$((Split-Path $here))' 'hotkeys\Obsidian.ahk') }
# <<< windows-customization.2027 <<<
"@

$profDir = Split-Path $PROFILE
New-Item -ItemType Directory -Force $profDir | Out-Null
$existing = if (Test-Path $PROFILE) { Get-Content $PROFILE -Raw } else { '' }
if ($null -eq $existing) { $existing = '' }
$existing = [regex]::Replace($existing, '(?s)# >>> windows-customization\.2027 >>>.*?# <<< windows-customization\.2027 <<<\r?\n?', '')
Set-Content $PROFILE ($existing.TrimEnd() + "`r`n" + $block + "`r`n") -Encoding UTF8
Write-Host "     + PowerShell profile updated: $PROFILE" -ForegroundColor DarkGray

# PowerShell 7 reads a different profile path - point it at the same block
$pwshProfile = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'PowerShell\Microsoft.PowerShell_profile.ps1'
New-Item -ItemType Directory -Force (Split-Path $pwshProfile) | Out-Null
$p7 = if (Test-Path $pwshProfile) { Get-Content $pwshProfile -Raw } else { '' }
if ($null -eq $p7) { $p7 = '' }
$p7 = [regex]::Replace($p7, '(?s)# >>> windows-customization\.2027 >>>.*?# <<< windows-customization\.2027 <<<\r?\n?', '')
Set-Content $pwshProfile ($p7.TrimEnd() + "`r`n" + $block + "`r`n") -Encoding UTF8
