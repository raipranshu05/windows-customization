<#
.SYNOPSIS
  Jarvis: find what is filling a drive. Read-only - it deletes nothing.

.EXAMPLE
  .\jarvis\Get-DiskHogs.ps1            # C: drive, biggest folders in your profile + known caches
  .\jarvis\Get-DiskHogs.ps1 -Top 15
#>
param([int]$Top = 10)
$ErrorActionPreference = 'SilentlyContinue'

function Get-FolderGB([string]$Path) {
    if (-not (Test-Path $Path)) { return 0 }
    $sum = (Get-ChildItem $Path -Recurse -File -Force -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    return [math]::Round($sum / 1GB, 2)
}

$c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
Write-Output ("C: {0} GB free of {1} GB" -f [math]::Round($c.FreeSpace / 1GB), [math]::Round($c.Size / 1GB))

Write-Output "`nKNOWN CACHES (usually safe to clear - ask before deleting)"
$caches = [ordered]@{
    'Windows temp (user)'      = $env:TEMP
    'Windows temp (system)'    = "$env:WINDIR\Temp"
    'Windows Update downloads' = "$env:WINDIR\SoftwareDistribution\Download"
    'npm cache'                = "$env:LOCALAPPDATA\npm-cache"
    'pip cache'                = "$env:LOCALAPPDATA\pip\Cache"
    'Chrome cache'             = "$env:LOCALAPPDATA\Google\Chrome\User Data\Default\Cache"
    'Edge cache'               = "$env:LOCALAPPDATA\Microsoft\Edge\User Data\Default\Cache"
    'Recycle Bin'              = 'C:\$Recycle.Bin'
}
foreach ($k in $caches.Keys) {
    $gb = Get-FolderGB $caches[$k]
    if ($gb -ge 0.05) { Write-Output ("  {0,-26} {1,7} GB" -f $k, $gb) }
}

Write-Output "`nBIGGEST FOLDERS IN YOUR PROFILE"
Get-ChildItem $env:USERPROFILE -Directory -Force |
    Where-Object { $_.Attributes -notmatch 'ReparsePoint' } |
    ForEach-Object { [pscustomobject]@{ Folder = $_.Name; GB = Get-FolderGB $_.FullName } } |
    Sort-Object GB -Descending | Select-Object -First $Top |
    ForEach-Object { Write-Output ("  {0,-30} {1,7} GB" -f $_.Folder, $_.GB) }

Write-Output "`nBIGGEST FOLDERS IN AppData\Local"
Get-ChildItem "$env:LOCALAPPDATA" -Directory -Force |
    ForEach-Object { [pscustomobject]@{ Folder = $_.Name; GB = Get-FolderGB $_.FullName } } |
    Sort-Object GB -Descending | Select-Object -First $Top |
    ForEach-Object { Write-Output ("  {0,-30} {1,7} GB" -f $_.Folder, $_.GB) }

Write-Output "`nLARGEST FILES IN Downloads"
Get-ChildItem "$env:USERPROFILE\Downloads" -File -Recurse -Force | Sort-Object Length -Descending | Select-Object -First $Top |
    ForEach-Object { Write-Output ("  {0,-50} {1,7} GB" -f $_.Name, [math]::Round($_.Length / 1GB, 2)) }
