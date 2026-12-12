<#
  Turns taskbar auto-hide on/off through the Windows taskbar API (takes effect
  immediately, unlike the StuckRects3 registry value on newer builds), and tells
  the taskbar to reload its settings (search box style, colours).
#>
param([switch]$On, [switch]$RefreshOnly)
if (-not ('Tb2027' -as [type])) {
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class Tb2027 {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int l, t, r, b; }
  [StructLayout(LayoutKind.Sequential)] public struct APPBARDATA { public int cbSize; public IntPtr hWnd; public uint uCallbackMessage; public uint uEdge; public RECT rc; public IntPtr lParam; }
  [DllImport("shell32.dll")] static extern IntPtr SHAppBarMessage(uint msg, ref APPBARDATA d);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr FindWindow(string c, string w);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageTimeout(IntPtr h, uint m, UIntPtr w, string l, uint f, uint t, out UIntPtr r);
  public static int SetAutoHide(bool on) {
    var d = new APPBARDATA(); d.cbSize = Marshal.SizeOf(d); d.hWnd = FindWindow("Shell_TrayWnd", null);
    d.lParam = (IntPtr)(on ? 1 : 2);           // ABS_AUTOHIDE : ABS_ALWAYSONTOP
    SHAppBarMessage(10, ref d);                 // ABM_SETSTATE
    return (int)SHAppBarMessage(4, ref d);      // ABM_GETSTATE
  }
  public static void Broadcast(string s) { UIntPtr r; SendMessageTimeout((IntPtr)0xffff, 0x1A, UIntPtr.Zero, s, 2, 3000, out r); }
}
'@
}
if (-not $RefreshOnly) { [void][Tb2027]::SetAutoHide([bool]$On) }
[Tb2027]::Broadcast('TraySettings')
[Tb2027]::Broadcast('ImmersiveColorSet')
