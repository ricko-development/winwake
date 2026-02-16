# ========================================
# Guardian Process
# Monitors main script and kills VLC when it exits
# ========================================

param(
    [int]$MainPID,
    [int]$VlcPID
)

# Wait for main PowerShell process to exit
$mainProcess = Get-Process -Id $MainPID -ErrorAction SilentlyContinue
if ($mainProcess) {
    $mainProcess.WaitForExit()
}

# When main process exits, kill VLC
Start-Sleep -Milliseconds 500

$vlcProcess = Get-Process -Id $VlcPID -ErrorAction SilentlyContinue
if ($vlcProcess) {
    Stop-Process -Id $VlcPID -Force -ErrorAction SilentlyContinue
}

# Force kill all VLC if needed
Start-Sleep -Milliseconds 500
Get-Process -Name "vlc" -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
