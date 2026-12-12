# windows-customization.2027 — Obsidian

A dark, minimal, premium setup for Windows 11, applied with one script and undone with another.
Every change is per-user. Windows security is never touched: Defender, UAC, SmartScreen, Firewall and Windows Update stay as they are.

![desktop](wallpapers/desktop-obsidian-aurora.png)

## Run it

Open PowerShell in this folder, then run:

```powershell
powershell -ExecutionPolicy Bypass -File .\Install-Customization.ps1 -InstallApps
```

- `-InstallApps` installs the companion apps from winget: PowerToys, AutoHotkey v2, Oh My Posh, PowerShell 7, TranslucentTB and Lively Wallpaper. Leave it out to change settings only.
- `-ClassicContextMenu` brings back the full right-click menu.
- `-CleanDesktop` hides desktop icons, leaving only the wallpaper. To show them again, right-click the desktop > View > Show desktop icons.
- `-AutoHideTaskbar` hides the taskbar until you move the mouse to the bottom of the screen.
- `-SkipLook`, `-SkipTaskbar`, `-SkipExplorer`, `-SkipTerminal` and `-SkipHotkeys` leave out a section.

Undo everything:

```powershell
powershell -ExecutionPolicy Bypass -File .\Restore-Customization.ps1
```

The installer saves the old value of every setting it changes to `backups\<time>\` (this folder is not committed). The restore script puts each value back exactly as it was.

## What it changes

| Area | Changes |
|---|---|
| Look | Dark mode, transparency on, muted indigo accent, no coloured title bars |
| Wallpapers | Custom 4K "Obsidian Aurora" desktop and "Obsidian Horizon" lock screen, with lock-screen tips turned off |
| Live wallpaper | A slowly moving aurora drawn on the graphics card, with a clock, the date, a greeting and CPU/RAM use. It runs in Lively, which pauses it while an app is full screen. Change the speed, glow, clock or name in Lively > Customise |
| Feel | Menus open in 120 ms instead of 400 ms, a greeting appears at sign-in, and Win+` opens a drop-down terminal |
| Taskbar & Start | Search shown as an icon only, Task View, Widgets, Chat and Copilot buttons hidden, no Start recommendations or ads, no web results in search, **End task** added to the right-click menu |
| Explorer | File extensions and hidden files shown, opens to This PC, no OneDrive promotions |
| Terminal | Acrylic "Obsidian" colour scheme, Nerd Font, bar cursor, Oh My Posh prompt, history predictions, aliases (`ll`, `..`, `mkcd`, `touch`, `which`, `desk`) |
| Taskbar transparency | TranslucentTB makes the taskbar clear or acrylic (choose the style from its tray icon) |

## Hotkeys

Press **Win+Shift+/** to see this list on screen.

| Keys | Action |
|---|---|
| Win+J | Show / hide Claude (Jarvis) |
| Win+Shift+J | Jarvis status report |
| Win+Enter | Terminal |
| Win+` | Drop-down terminal (press again to hide) |
| Win+Shift+B / C / P / D | Browser / code editor / Desktop / Downloads |
| Win+Shift+N / X / M | Notepad / Calculator / Task Manager |
| Win+Shift+Q | Close window |
| Win+Shift+T | Keep window on top |
| Win+Shift+F | Maximise or restore |
| Win+Shift+O | Change window transparency |
| Win+Alt+Up / Down / M | Volume up / down / mute |
| Win+Alt+P / Left / Right | Play or pause / previous / next |
| Win+Alt+S / W / B | Settings / Wi-Fi / Bluetooth |
| `;date` `;time` `;shrug` | Text expansions |

PowerToys adds **Win+Alt+Space** (Command Palette launcher), **Win+Shift+`** (FancyZones window layouts) and keyboard remapping.

## Jarvis

Claude as a Jarvis-style personal assistant for this PC.

| Piece | What it does |
|---|---|
| `jarvis/CLAUDE.md` | Gives Claude its Jarvis voice, plus a playbook for status, projects, disk space, email and briefings. It applies to Claude sessions opened in the `jarvis` folder |
| `jarvis/Get-Status.ps1` | Read-only report of CPU, RAM, battery, disks, network, Defender, pending restarts, your Desktop projects (with git state) and recent downloads. Add `-Updates` to check Windows Update |
| `jarvis/Get-DiskHogs.ps1` | Read-only: finds what is filling C: (caches, big folders, big downloads) |
| `jarvis/Watch-System.ps1` | Raises a desktop alert for low battery, a nearly full drive, memory pressure, the internet dropping, Defender being off or a pending restart. Each alert has a cooldown |
| `jarvis/Register-Jarvis.ps1` | Runs the watcher every 15 minutes as a per-user scheduled task with no window. `-Remove` turns it off |
| **Win+J** / **Win+Shift+J** | Show or hide Claude / open a quick status report |

Email and messages: connect Gmail or Outlook in Claude's connectors, and Jarvis can read and summarise them.

## Regenerate the wallpapers

```powershell
powershell -ExecutionPolicy Bypass -File .\wallpapers\New-Wallpapers.ps1
```

To change the colours or the layout, edit the glow rows at the bottom of that script.
