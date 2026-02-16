# ========================================
# WinWake - Windows Keep Awake System
# Prevents system sleep by looping a video
# and simulating mouse movements
# ========================================

# === Load Configuration ===
$configPath = Join-Path $PSScriptRoot "config.json"

# Create default config if not exists
if (!(Test-Path $configPath)) {
    $defaultConfig = @{
        vlc_path = "D:\installs\VideoLAN\VLC\vlc.exe"
        video_duration = 10
        mouse_move_interval = 10
    }
    $defaultConfig | ConvertTo-Json | Set-Content -Path $configPath -Encoding UTF8
    Write-Host "[INFO] Created default config.json"
}

# Load config
try {
    $config = Get-Content -Path $configPath -Raw | ConvertFrom-Json
} catch {
    Write-Host "[ERROR] Failed to load config.json: $_"
    Write-Host "[ERROR] Using default values"
    $config = @{
        vlc_path = "D:\installs\VideoLAN\VLC\vlc.exe"
        video_duration = 10
        mouse_move_interval = 10
    }
}

# === Configuration ===
$VLC_PATH = $config.vlc_path
$VIDEO_FILE = Join-Path $PSScriptRoot "black.mp4"
$FFMPEG_PATH = Join-Path $PSScriptRoot "ffmpeg\bin\ffmpeg.exe"

# === User Configurable Settings (env vars override config) ===
$VIDEO_DURATION = if ($env:VIDEO_DURATION) { $env:VIDEO_DURATION } else { $config.video_duration }
$MOUSE_MOVE_INTERVAL = if ($env:MOUSE_MOVE_INTERVAL) { $env:MOUSE_MOVE_INTERVAL } else { $config.mouse_move_interval }

# === Variables ===
$vlcProcess = $null
$jobObject = $null

# === Cleanup function ===
function Cleanup {
    Write-Host ""
    Write-Host "----------------------------------------"
    Write-Host "[CLEANUP] Stopping WinWake system..."

    if ($script:vlcProcess -and !$script:vlcProcess.HasExited) {
        Write-Host "[CLEANUP] Terminating VLC (PID: $($script:vlcProcess.Id))..."
        try {
            $script:vlcProcess.Kill()
            $script:vlcProcess.WaitForExit(2000)
        } catch {
            # Force kill all VLC processes
            Get-Process -Name "vlc" -ErrorAction SilentlyContinue | Stop-Process -Force
        }
    }

    Write-Host "[INFO] WinWake system stopped"
    Write-Host "----------------------------------------"
}

# Register exit handler - this runs on ANY exit including window close
$null = Register-EngineEvent PowerShell.Exiting -Action {
    # Kill VLC on script exit
    Get-Process -Name "vlc" -ErrorAction SilentlyContinue | Stop-Process -Force
}

# ========================================
# Main Program
# ========================================

Write-Host ""
Write-Host "[INFO] Starting WinWake System"
Write-Host "[INFO] Press CTRL+C or close window to stop"
Write-Host "----------------------------------------"
Write-Host "[CONFIG] Video duration: ${VIDEO_DURATION}s"
Write-Host "[CONFIG] Mouse interval: ${MOUSE_MOVE_INTERVAL}s"
Write-Host "----------------------------------------"

# === Check VLC dependency ===
if (!(Test-Path $VLC_PATH)) {
    Write-Host "[ERROR] VLC not found: $VLC_PATH"
    Write-Host "[ERROR] Please install VLC or update VLC_PATH"
    Read-Host "Press Enter to exit"
    exit 1
}

# === Generate or regenerate black.mp4 if needed ===
$needsRegeneration = $false
$durationFile = Join-Path $PSScriptRoot ".video_duration"

if (!(Test-Path $VIDEO_FILE)) {
    Write-Host "[WARN] Video file not found: $VIDEO_FILE"
    $needsRegeneration = $true
} elseif (Test-Path $durationFile) {
    # Check if duration has changed
    $storedDuration = Get-Content $durationFile -ErrorAction SilentlyContinue
    if ($storedDuration -ne $VIDEO_DURATION) {
        Write-Host "[INFO] Video duration changed from ${storedDuration}s to ${VIDEO_DURATION}s"
        $needsRegeneration = $true
    }
} else {
    # Duration file doesn't exist, assume regeneration needed
    $needsRegeneration = $true
}

if ($needsRegeneration) {
    if (!(Test-Path $FFMPEG_PATH)) {
        Write-Host "[ERROR] FFmpeg not found: $FFMPEG_PATH" -ForegroundColor Red
        Write-Host ""
        Write-Host "FFmpeg is required to generate the black video file." -ForegroundColor Yellow
        Write-Host "Please run the download script to automatically download FFmpeg:" -ForegroundColor Yellow
        Write-Host ""
        Write-Host "  .\download-ffmpeg.ps1" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "Or download manually from:" -ForegroundColor Yellow
        Write-Host "  https://github.com/BtbN/FFmpeg-Builds/releases" -ForegroundColor Cyan
        Write-Host ""
        Read-Host "Press Enter to exit"
        exit 2
    }

    Write-Host "[INFO] Generating black.mp4 (${VIDEO_DURATION}s duration)..."
    $ffmpegArgs = @(
        "-f", "lavfi",
        "-i", "color=c=black:s=640x480:d=$VIDEO_DURATION",
        "-t", "$VIDEO_DURATION",
        "-c:v", "libx264",
        "-pix_fmt", "yuv420p",
        "$VIDEO_FILE",
        "-y"
    )
    $null = & $FFMPEG_PATH @ffmpegArgs 2>&1

    if (!(Test-Path $VIDEO_FILE)) {
        Write-Host "[ERROR] Failed to generate video file"
        Read-Host "Press Enter to exit"
        exit 3
    }

    # Save current duration
    $VIDEO_DURATION | Out-File -FilePath $durationFile -Force

    Write-Host "[SUCCESS] Video file generated successfully"
}

# === Launch VLC ===
Write-Host "[INFO] Launching VLC player..."
try {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $VLC_PATH
    $psi.Arguments = "--loop --no-video-title-show `"$VIDEO_FILE`""
    $psi.UseShellExecute = $false

    $vlcProcess = [System.Diagnostics.Process]::Start($psi)

    if (!$vlcProcess) {
        throw "Failed to start VLC"
    }
} catch {
    Write-Host "[ERROR] Failed to launch VLC: $_"
    Read-Host "Press Enter to exit"
    exit 4
}

# === Wait for VLC initialization ===
Start-Sleep -Seconds 2

if ($vlcProcess.HasExited) {
    Write-Host "[ERROR] VLC process terminated unexpectedly"
    Read-Host "Press Enter to exit"
    exit 5
}

Write-Host "[INFO] VLC process ID: $($vlcProcess.Id)"

# === Launch guardian process to monitor and kill VLC ===
$guardianScript = Join-Path $PSScriptRoot "guardian.ps1"
$currentPID = $PID
$vlcPID = $vlcProcess.Id
Start-Process powershell -ArgumentList "-WindowStyle Hidden -ExecutionPolicy Bypass -File `"$guardianScript`" -MainPID $currentPID -VlcPID $vlcPID" -WindowStyle Hidden

Write-Host "[INFO] WinWake system is now active"
Write-Host "[INFO] Guardian process started - VLC will close when window closes"
Write-Host "----------------------------------------"

# === Define mouse movement function ===
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class Mouse {
    [DllImport("user32.dll")]
    public static extern bool SetCursorPos(int X, int Y);
}
"@

# === Main loop: Monitor VLC and move mouse ===
try {
    while ($true) {
        # Check if VLC is still running
        if ($vlcProcess.HasExited) {
            Write-Host "[INFO] VLC process terminated, exiting..."
            break
        }

        # Simulate mouse movement
        $x = Get-Random -Minimum 200 -Maximum 400
        $y = Get-Random -Minimum 200 -Maximum 400
        [Mouse]::SetCursorPos($x, $y) | Out-Null
        Write-Host "[MOUSE] Movement simulated at $(Get-Date -Format 'HH:mm:ss')"

        # Wait before next iteration
        Start-Sleep -Seconds $MOUSE_MOVE_INTERVAL
    }
}
catch {
    Write-Host "[INFO] Script interrupted"
}
finally {
    Cleanup
}
