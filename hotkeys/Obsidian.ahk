; windows-customization.2027 - Obsidian hotkeys (AutoHotkey v2)
; Win+Shift+/  shows this list on screen.
; Edit freely, then right-click the tray icon > Reload.
#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent
TraySetIcon("shell32.dll", 44)
A_IconTip := "Obsidian Hotkeys  (Win+Shift+/ for help)"

; ------------------------------------------------------------ greeting at sign-in
SetTimer(Greet, -2500)

; ------------------------------------------------------------ launch
#Enter::     Run("wt.exe")                                   ; Win+Enter        terminal
~#SC029:: {                                                  ; Win+`            drop-down terminal (press again to hide)
    ; Terminal's own Win+` handles show/hide while it runs; start it if it isn't running
    if !ProcessExist("WindowsTerminal.exe")
        Run("wt.exe -w _quake")
}
#+Enter::    Run("*RunAs wt.exe")                            ; Win+Shift+Enter  admin terminal (UAC still asks)
#j::         SummonJarvis()                                  ; Win+J            Jarvis (Claude): show / hide
#+j::        JarvisStatus()                                  ; Win+Shift+J      Jarvis status report
#+b::        Run("chrome.exe")                               ; Win+Shift+B      browser
#+c::        LaunchEditor()                                  ; Win+Shift+C      code editor
#+p::        Run(A_Desktop)                                  ; Win+Shift+P      projects (Desktop)
#+d::        Run(EnvGet("USERPROFILE") "\Downloads")         ; Win+Shift+D      Downloads
#+n::        Run("notepad.exe")                              ; Win+Shift+N      quick note
#+x::        Run("calc.exe")                                 ; Win+Shift+X      calculator
#+m::        Run("taskmgr.exe")                              ; Win+Shift+M      Task Manager

; ------------------------------------------------------------ windows
#+q::        WinClose("A")                                   ; Win+Shift+Q      close window
#+t::        ToggleOnTop()                                   ; Win+Shift+T      pin window on top
#+f::        ToggleMax()                                     ; Win+Shift+F      maximise / restore
#+h::        WinMinimize("A")                                ; Win+Shift+H      hide (minimise)
#+o::        WinFade()                                       ; Win+Shift+O      cycle window transparency

; ------------------------------------------------------------ media & system
#!Up::       Send("{Volume_Up 2}")                           ; Win+Alt+Up       volume up
#!Down::     Send("{Volume_Down 2}")                         ; Win+Alt+Down     volume down
#!m::        Send("{Volume_Mute}")                           ; Win+Alt+M        mute
#!p::        Send("{Media_Play_Pause}")                      ; Win+Alt+P        play / pause
#!Right::    Send("{Media_Next}")                            ; Win+Alt+Right    next track
#!Left::     Send("{Media_Prev}")                            ; Win+Alt+Left     previous track
#!s::        Run("ms-settings:")                             ; Win+Alt+S        Settings
#!w::        Run("ms-settings:network-wifi")                 ; Win+Alt+W        Wi-Fi
#!b::        Run("ms-settings:bluetooth")                    ; Win+Alt+B        Bluetooth

; ------------------------------------------------------------ text
:*:;date:: {
    SendText(FormatTime(, "yyyy-MM-dd"))
}
:*:;time:: {
    SendText(FormatTime(, "HH:mm"))
}
:*:;shrug::¯\_(ツ)_/¯

; ------------------------------------------------------------ help
#+/::        ShowHelp()                                      ; Win+Shift+/      this cheat sheet

; ============================================================ helpers
SummonJarvis() {
    ; bring the Claude app forward, minimise it if it's already in front, launch it if closed
    if hwnd := WinExist("ahk_exe Claude.exe") {
        if WinActive(hwnd)
            WinMinimize(hwnd)
        else {
            if WinGetMinMax(hwnd) = -1
                WinRestore(hwnd)
            WinActivate(hwnd)
        }
    } else
        Run("shell:AppsFolder\Claude_pzs8sxrjxfjjc!Claude")
}

JarvisStatus() {
    ; quick status in a terminal window, without asking Claude
    script := A_ScriptDir "\..\jarvis\Get-Status.ps1"
    Run('wt.exe powershell -NoExit -NoProfile -ExecutionPolicy Bypass -File "' script '" -Section System,Projects')
}

Greet() {
    h := A_Hour + 0
    part := h < 5 ? "Still up" : h < 12 ? "Good morning" : h < 17 ? "Good afternoon" : h < 22 ? "Good evening" : "Good night"
    first := StrSplit(A_UserName, " ")[1]
    first := StrUpper(SubStr(first, 1, 1)) StrLower(SubStr(first, 2))
    Toast(part ", " first "  ·  " FormatTime(, "dddd d MMMM"), 3200)
}

LaunchEditor() {
    for exe in ["code", "cursor", "notepad"] {
        try {
            Run(exe)
            return
        }
    }
}

ToggleOnTop() {
    hwnd := WinExist("A")
    WinSetAlwaysOnTop(-1, hwnd)
    on := WinGetExStyle(hwnd) & 0x8
    Toast(on ? "Pinned on top" : "Unpinned")
}

ToggleMax() {
    if WinGetMinMax("A") = 1
        WinRestore("A")
    else
        WinMaximize("A")
}

WinFade() {
    static levels := [255, 235, 210, 180]
    hwnd := WinExist("A")
    cur := WinGetTransparent(hwnd)
    cur := cur = "" ? 255 : cur
    next := 255
    for i, v in levels {
        if (v = cur) {
            next := levels[Mod(i, levels.Length) + 1]
            break
        }
    }
    WinSetTransparent(next = 255 ? "Off" : next, hwnd)
    Toast("Opacity " Round(next / 255 * 100) "%")
}

Toast(text, ms := 1200) {
    static g := 0
    if g
        g.Destroy()
    g := Gui("-Caption +AlwaysOnTop +ToolWindow +E0x20")
    g.BackColor := "15161E"
    g.SetFont("s11 cE6E8FF", "Segoe UI Variable Text")
    g.MarginX := 22, g.MarginY := 12
    g.AddText(, text)
    g.Show("NoActivate AutoSize xCenter y" (A_ScreenHeight - 160))
    WinSetTransparent(225, g)
    SetTimer(() => (g ? (g.Destroy(), g := 0) : 0), -ms)
}

ShowHelp() {
    help := "
    (
JARVIS
  Win+J               Show / hide Claude (Jarvis)
  Win+Shift+J         Status report

LAUNCH
  Win+Enter           Terminal
  Win+`               Drop-down terminal
  Win+Shift+Enter     Admin terminal
  Win+Shift+B         Browser
  Win+Shift+C         Code editor
  Win+Shift+P         Projects (Desktop)
  Win+Shift+D         Downloads
  Win+Shift+N         Notepad
  Win+Shift+X         Calculator
  Win+Shift+M         Task Manager

WINDOWS
  Win+Shift+Q         Close window
  Win+Shift+T         Pin on top
  Win+Shift+F         Maximise / restore
  Win+Shift+H         Minimise
  Win+Shift+O         Window transparency

MEDIA & SYSTEM
  Win+Alt+Up/Down     Volume
  Win+Alt+M           Mute
  Win+Alt+P           Play / pause
  Win+Alt+Left/Right  Prev / next track
  Win+Alt+S / W / B   Settings / Wi-Fi / Bluetooth

TEXT
  ;date  ;time  ;shrug
    )"
    g := Gui("+AlwaysOnTop -MinimizeBox", "Obsidian Hotkeys")
    g.BackColor := "0F1017"
    g.SetFont("s10 cD8DAF0", "Cascadia Mono")
    g.MarginX := 28, g.MarginY := 22
    g.AddText(, help)
    g.OnEvent("Escape", (*) => g.Destroy())
    g.Show()
    WinSetTransparent(240, g)
}
