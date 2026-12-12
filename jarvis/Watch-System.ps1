<#
.SYNOPSIS
  Jarvis watcher: checks the PC and pops a desktop alert when something needs you.

.DESCRIPTION
  Run every 15 minutes by the "Jarvis Watch" scheduled task (see Register-Jarvis.ps1).
  Read-only apart from its own small state file. Each alert has a cooldown so you
  are not nagged: the same alert repeats at most every few hours.

  Alerts:
    - battery low (<= 20%) while unplugged, critical at <= 10%
    - a drive under 10% free
    - memory above 92% used
    - internet down (after it was up)
    - Defender real-time protection off
    - restart pending for updates (once a day)

.PARAMETER Test
  Show one sample alert so you can see what they look like.
#>
param([switch]$Test)
$ErrorActionPreference = 'SilentlyContinue'
$stateFile = Join-Path $env:LOCALAPPDATA 'Jarvis\watch-state.json'
New-Item -ItemType Directory -Force (Split-Path $stateFile) | Out-Null
$state = @{}
if (Test-Path $stateFile) {
    (Get-Content $stateFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $state[$_.Name] = $_.Value }
}

function Show-Alert([string]$Title, [string]$Body) {
    [void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
    [void][Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime]
    $esc = { param($s) [Security.SecurityElement]::Escape($s) }
    $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
    $xml.LoadXml(@"
<toast>
  <visual><binding template="ToastGeneric">
    <text>$(& $esc $Title)</text>
    <text>$(& $esc $Body)</text>
    <text placement="attribution">Jarvis</text>
  </binding></visual>
</toast>
"@)
    # PowerShell's own app id, so no extra registration is needed
    $appId = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
    [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($appId).Show(
        [Windows.UI.Notifications.ToastNotification]::new($xml))
}

function Send-Once([string]$Key, [double]$CooldownHours, [string]$Title, [string]$Body) {
    $last = if ($state.ContainsKey($Key)) { [datetime]$state[$Key] } else { [datetime]::MinValue }
    if (((Get-Date) - $last).TotalHours -ge $CooldownHours) {
        Show-Alert $Title $Body
        $state[$Key] = (Get-Date).ToString('o')
    }
}

if ($Test) {
    Show-Alert 'Jarvis is online' 'Desktop alerts are working. I will only speak up when something needs you.'
    return
}

# battery
$bat = Get-CimInstance Win32_Battery | Select-Object -First 1
if ($bat -and $bat.BatteryStatus -eq 1) {
    $pct = $bat.EstimatedChargeRemaining
    if ($pct -le 10)     { Send-Once 'battery-critical' 0.25 "Battery critical: $pct%" 'Plug in now. Save your work.' }
    elseif ($pct -le 20) { Send-Once 'battery-low' 1 "Battery low: $pct%" 'Time to find the charger.' }
}

# disks
Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object {
    $free = 100 * $_.FreeSpace / $_.Size
    if ($free -lt 10) {
        Send-Once "disk-$($_.DeviceID)" 24 ("Drive {0} is almost full" -f $_.DeviceID) ("{0} GB left ({1:N0}%). Ask me to find what's taking space." -f [math]::Round($_.FreeSpace / 1GB), $free)
    }
}

# memory
$os = Get-CimInstance Win32_OperatingSystem
$used = 100 * (1 - $os.FreePhysicalMemory / $os.TotalVisibleMemorySize)
if ($used -gt 92) {
    $top = Get-Process | Group-Object ProcessName | ForEach-Object {
        [pscustomobject]@{ n = $_.Name; mb = ($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB } } |
        Sort-Object mb -Descending | Select-Object -First 2
    Send-Once 'memory' 3 ("Memory at {0:N0}%" -f $used) ("Heaviest: " + (($top | ForEach-Object { "{0} ({1:N1} GB)" -f $_.n, ($_.mb / 1024) }) -join ', '))
}

# internet (alert only on a change from up to down)
$online = Test-Connection -ComputerName 1.1.1.1 -Count 2 -Quiet
if (-not $online -and $state['online'] -eq $true) { Show-Alert 'Internet is down' 'Your PC lost its connection.' }
$state['online'] = $online

# Defender
$mp = Get-MpComputerStatus
if ($mp -and -not $mp.RealTimeProtectionEnabled) {
    Send-Once 'defender' 6 'Defender protection is off' 'Real-time protection is turned off. Turn it back on in Windows Security.'
}

# pending restart
$reboot = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
          (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
if ($reboot) { Send-Once 'reboot' 24 'Restart pending' 'Windows needs a restart to finish installing updates.' }

$state | ConvertTo-Json | Set-Content $stateFile -Encoding UTF8
