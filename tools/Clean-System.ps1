<#
  Safe system cleanup (run as admin). Only removes files Windows rebuilds or no
  longer needs; never personal files.
    1. Windows Update download cache (re-downloaded if ever needed)
    2. System temp folder
    3. Component store cleanup: DISM /StartComponentCleanup removes superseded
       update files. It does NOT use /ResetBase, so installed updates can still
       be uninstalled.
  Writes a log next to itself: Clean-System.log
  -RestartWhenDone restarts the PC 2 minutes after finishing (cancel: shutdown /a)
#>
param([switch]$RestartWhenDone)
$log = Join-Path $PSScriptRoot 'Clean-System.log'
function Log($m) { "$(Get-Date -Format 'HH:mm:ss')  $m" | Tee-Object -FilePath $log -Append }
$disk = { [math]::Round((Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace / 1GB, 2) }
Set-Content $log '' -Encoding UTF8
Log "Start. C: free = $(& $disk) GB"

Log "Clearing Windows Update download cache"
Stop-Service wuauserv, bits -Force -ErrorAction SilentlyContinue
Get-ChildItem 'C:\Windows\SoftwareDistribution\Download' -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
Start-Service bits, wuauserv -ErrorAction SilentlyContinue
Log "  C: free = $(& $disk) GB"

Log "Clearing system temp"
Get-ChildItem 'C:\Windows\Temp' -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
Log "  C: free = $(& $disk) GB"

Log "Component store cleanup (DISM) - this can take a while"
& dism.exe /Online /Cleanup-Image /StartComponentCleanup /NoRestart | Out-File -FilePath $log -Append -Encoding UTF8
Log "DISM exit code $LASTEXITCODE"
Log "Done. C: free = $(& $disk) GB"
if ($RestartWhenDone) {
    Log "Restarting in 2 minutes to finish Windows updates (cancel with: shutdown /a)"
    & shutdown.exe /r /t 120 /c "Cleanup finished. Restarting in 2 minutes to finish Windows updates. Save your work. Cancel: shutdown /a"
}
