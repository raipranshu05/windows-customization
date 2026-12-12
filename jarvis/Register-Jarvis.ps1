<#
.SYNOPSIS
  Turns the Jarvis watcher on (or off with -Remove).

.DESCRIPTION
  Creates a per-user scheduled task "Jarvis Watch" that runs Watch-System.ps1
  every 15 minutes, silently (no window), only while you're signed in.
  No admin rights needed.
#>
param([switch]$Remove)
$name = 'Jarvis Watch'
if ($Remove) {
    Unregister-ScheduledTask -TaskName $name -Confirm:$false -ErrorAction SilentlyContinue
    Write-Host "Jarvis watcher removed." -ForegroundColor Yellow
    return
}
$script = Join-Path $PSScriptRoot 'Watch-System.ps1'
# conhost --headless runs PowerShell with no window flashing up
$action  = New-ScheduledTaskAction -Execute 'conhost.exe' -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$script`""
$trigger = New-ScheduledTaskTrigger -Once -At (Get-Date).AddMinutes(1) -RepetitionInterval (New-TimeSpan -Minutes 15)
$settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable `
            -ExecutionTimeLimit (New-TimeSpan -Minutes 2) -MultipleInstances IgnoreNew
$principal = New-ScheduledTaskPrincipal -UserId "$env:USERDOMAIN\$env:USERNAME" -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $name -Action $action -Trigger $trigger -Settings $settings -Principal $principal `
    -Description 'Jarvis: checks battery, disks, memory, internet, Defender and pending restarts; alerts on the desktop.' -Force | Out-Null
Write-Host "Jarvis watcher on: checks every 15 minutes. Turn off with: .\jarvis\Register-Jarvis.ps1 -Remove" -ForegroundColor Green
