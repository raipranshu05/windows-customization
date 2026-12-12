<#
.SYNOPSIS
  Jarvis status report: what's happening on this PC and in your projects.

.DESCRIPTION
  Read-only. Changes nothing. Prints a short report that Claude (as Jarvis)
  reads aloud or summarises. Sections can be picked with -Section.

.EXAMPLE
  .\jarvis\Get-Status.ps1                      # everything
  .\jarvis\Get-Status.ps1 -Section System      # just the PC
  .\jarvis\Get-Status.ps1 -Section Projects
  .\jarvis\Get-Status.ps1 -Updates             # also check Windows Update (slower)
  .\jarvis\Get-Status.ps1 -Json                # machine-readable
#>
param(
    [ValidateSet('All', 'System', 'Projects', 'Downloads')]
    [string[]]$Section = 'All',
    [switch]$Updates,
    [switch]$Json,
    [string]$ProjectsRoot = [Environment]::GetFolderPath('Desktop')
)
$ErrorActionPreference = 'SilentlyContinue'
$want = { param($s) $Section -contains 'All' -or $Section -contains $s }
$report = [ordered]@{ generated = (Get-Date).ToString('yyyy-MM-dd HH:mm') }

function Format-Age([datetime]$t) {
    $d = (Get-Date) - $t
    if ($d.TotalMinutes -lt 60) { return "{0} min ago" -f [int]$d.TotalMinutes }
    if ($d.TotalHours -lt 24)   { return "{0} h ago" -f [int]$d.TotalHours }
    return "{0} days ago" -f [int]$d.TotalDays
}

# ------------------------------------------------------------------ system
if (& $want 'System') {
    $os  = Get-CimInstance Win32_OperatingSystem
    $cpu = (Get-CimInstance Win32_Processor | Measure-Object LoadPercentage -Average).Average
    $ramTotal = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
    $ramUsed  = [math]::Round(($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / 1MB, 1)
    $bat = Get-CimInstance Win32_Battery | Select-Object -First 1
    $batStatus = switch ($bat.BatteryStatus) { 1 { 'on battery' } 2 { 'plugged in' } 3 { 'fully charged' } 6 { 'charging' } default { $null } }
    $disks = Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object {
        [ordered]@{ drive = $_.DeviceID; freeGB = [math]::Round($_.FreeSpace / 1GB); totalGB = [math]::Round($_.Size / 1GB)
                    freePct = [math]::Round(100 * $_.FreeSpace / $_.Size) }
    }
    $procs = Get-Process | Where-Object { $_.Id -ne 0 } |
        Group-Object ProcessName | ForEach-Object {
            [ordered]@{ name = $_.Name; ramMB = [math]::Round(($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB) }
        } | Sort-Object { $_.ramMB } -Descending | Select-Object -First 5
    $wifi = (netsh wlan show interfaces) -match '^\s+SSID\s+:' | ForEach-Object { ($_ -split ':', 2)[1].Trim() } | Select-Object -First 1
    $online = Test-Connection -ComputerName 1.1.1.1 -Count 1 -Quiet
    $pendingReboot = (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') -or
                     (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending')
    $defender = Get-MpComputerStatus
    $sys = [ordered]@{
        uptime        = (Format-Age $os.LastBootUpTime) -replace ' ago', ''
        cpuPct        = [int]$cpu
        ramUsedGB     = $ramUsed
        ramTotalGB    = $ramTotal
        battery       = if ($bat) { "$($bat.EstimatedChargeRemaining)% $batStatus".Trim() } else { 'no battery' }
        disks         = @($disks)
        topRam        = @($procs)
        network       = if ($online) { if ($wifi) { "online (Wi-Fi: $wifi)" } else { 'online' } } else { 'OFFLINE' }
        rebootPending = [bool]$pendingReboot
        defender      = if ($defender) { "real-time " + $(if ($defender.RealTimeProtectionEnabled) { 'on' } else { 'OFF' }) + ", signatures " + (Format-Age $defender.AntivirusSignatureLastUpdated) } else { 'unknown' }
    }
    if ($Updates) {
        try {
            $s = (New-Object -ComObject Microsoft.Update.Session).CreateUpdateSearcher()
            $r = $s.Search("IsInstalled=0 and IsHidden=0")
            $sys.windowsUpdates = @($r.Updates | ForEach-Object { $_.Title })
        } catch { $sys.windowsUpdates = 'could not check' }
    }
    $report.system = $sys
}

# ------------------------------------------------------------------ projects
if (& $want 'Projects') {
    $projects = Get-ChildItem $ProjectsRoot -Directory | ForEach-Object {
        $dir = $_.FullName
        $latest = Get-ChildItem $dir -Recurse -File -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -notmatch '\\(node_modules|\.git|\.next|dist|build|venv|\.venv|__pycache__|backups)\\' } |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
        $p = [ordered]@{ name = $_.Name; lastChange = if ($latest) { Format-Age $latest.LastWriteTime } else { 'empty' }
                         lastFile = if ($latest) { $latest.FullName.Substring($dir.Length + 1) } else { $null }
                         _sort = if ($latest) { $latest.LastWriteTime } else { [datetime]::MinValue } }
        if (Test-Path (Join-Path $dir '.git')) {
            $branch  = git -C $dir rev-parse --abbrev-ref HEAD 2>$null
            $dirty   = @(git -C $dir status --porcelain 2>$null).Count
            $ahead   = git -C $dir rev-list --count '@{u}..HEAD' 2>$null
            $lastMsg = git -C $dir log -1 --format='%s (%cr)' 2>$null
            $p.git = [ordered]@{ branch = $branch; uncommitted = $dirty; unpushed = if ($ahead) { [int]$ahead } else { 0 }; lastCommit = $lastMsg }
        } else { $p.git = $null }
        $p
    } | Sort-Object { $_._sort } -Descending
    foreach ($p in $projects) { $p.Remove('_sort') }
    $report.projects = @($projects)
}

# ------------------------------------------------------------------ downloads
if (& $want 'Downloads') {
    $dl = Join-Path $env:USERPROFILE 'Downloads'
    $report.recentDownloads = @(Get-ChildItem $dl -File -ErrorAction SilentlyContinue |
        Where-Object { $_.LastWriteTime -gt (Get-Date).AddDays(-2) } |
        Sort-Object LastWriteTime -Descending | Select-Object -First 5 |
        ForEach-Object { [ordered]@{ name = $_.Name; when = Format-Age $_.LastWriteTime; MB = [math]::Round($_.Length / 1MB, 1) } })
}

# ------------------------------------------------------------------ output
if ($Json) { $report | ConvertTo-Json -Depth 6; return }

Write-Output "JARVIS STATUS  -  $($report.generated)"
if ($report.system) {
    $s = $report.system
    Write-Output ""
    Write-Output "SYSTEM"
    Write-Output ("  CPU {0}%  |  RAM {1}/{2} GB  |  Battery {3}  |  Up {4}" -f $s.cpuPct, $s.ramUsedGB, $s.ramTotalGB, $s.battery, $s.uptime)
    Write-Output ("  Network: {0}  |  Defender: {1}" -f $s.network, $s.defender)
    foreach ($d in $s.disks) {
        $flag = if ($d.freePct -lt 10) { '  <-- LOW' } else { '' }
        Write-Output ("  Disk {0} {1} GB free of {2} GB ({3}%){4}" -f $d.drive, $d.freeGB, $d.totalGB, $d.freePct, $flag)
    }
    Write-Output ("  Heaviest apps: " + (($s.topRam | ForEach-Object { "$($_.name) $($_.ramMB) MB" }) -join ', '))
    if ($s.rebootPending) { Write-Output "  A restart is pending to finish updates." }
    if ($s.windowsUpdates) {
        if ($s.windowsUpdates -is [string]) { Write-Output "  Windows Update: $($s.windowsUpdates)" }
        elseif ($s.windowsUpdates.Count) { Write-Output "  Windows Update: $($s.windowsUpdates.Count) waiting - $($s.windowsUpdates -join '; ')" }
        else { Write-Output "  Windows Update: up to date" }
    }
}
if ($report.projects) {
    Write-Output ""
    Write-Output "PROJECTS (most recent first)"
    foreach ($p in $report.projects) {
        $when = if ($p.lastChange -eq 'empty') { 'empty' } else { "changed $($p.lastChange)" }
        $line = "  {0,-28} {1}" -f $p.name, $when
        if ($p.git) {
            $g = $p.git
            $line += "  [git $($g.branch)"
            if ($g.uncommitted) { $line += ", $($g.uncommitted) uncommitted" }
            if ($g.unpushed)    { $line += ", $($g.unpushed) unpushed" }
            $line += "]"
        }
        Write-Output $line
    }
}
if ($report.Contains('recentDownloads')) {
    Write-Output ""
    Write-Output "DOWNLOADS (last 2 days)"
    if ($report.recentDownloads.Count) { foreach ($f in $report.recentDownloads) { Write-Output ("  {0}  ({1} MB, {2})" -f $f.name, $f.MB, $f.when) } }
    else { Write-Output "  nothing new" }
}
