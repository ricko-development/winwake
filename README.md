# WinWake

Keeps your Windows PC awake by playing a silent black video in VLC and moving the mouse periodically. Useful for preventing auto-sleep during long downloads, presentations, or monitoring sessions.

## Requirements

- Windows 10/11
- [VLC Media Player](https://www.videolan.org/vlc/)

## Usage

1. Install VLC if you don't have it
2. Update `vlc_path` in `config.json` to match your VLC installation path
3. Double-click `winwake.bat` to start
4. Press **CTRL+C** or close the window to stop

On the first run, a small black video file (`black.mp4`) is automatically generated using the bundled FFmpeg. It will be regenerated if you change the `video_duration` setting.

## How It Works

1. Loads settings from `config.json`
2. Generates a black MP4 video if needed (640x480, H.264, ~10KB)
3. Launches VLC in loop mode with the video
4. Moves the mouse to a random position every few seconds using the Windows API
5. A hidden guardian process monitors the main script and kills VLC when you close the window

## Configuration

Edit `config.json`:

```json
{
  "vlc_path": "C:\\Program Files\\VideoLAN\\VLC\\vlc.exe",
  "video_duration": 10,
  "mouse_move_interval": 10
}
```

| Option | Description |
|---|---|
| `vlc_path` | Full path to VLC executable |
| `video_duration` | Length of the generated black video in seconds |
| `mouse_move_interval` | Seconds between mouse movements |

## Project Structure

```
winwake/
├── winwake.bat       # Entry point (double-click to start)
├── winwake.ps1       # Main script
├── guardian.ps1      # Kills VLC when the main script exits
├── config.json       # Settings
└── ffmpeg/bin/       # Bundled FFmpeg for video generation
```

## Troubleshooting

- **VLC not found** - Update `vlc_path` in `config.json`. Common paths: `C:\Program Files\VideoLAN\VLC\vlc.exe` or `C:\Program Files (x86)\VideoLAN\VLC\vlc.exe`.
- **Video not updating after config change** - Delete `black.mp4` and `.video_duration`, then restart.
- **Mouse not moving** - Make sure PowerShell is not running as administrator.