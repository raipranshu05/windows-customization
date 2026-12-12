<#
  Generates the custom "Obsidian Aurora" wallpapers (desktop + lock screen)
  as 4K PNGs. Glows are true Gaussian falloffs computed per pixel with
  dithering, so there is no colour banding. Re-run any time:
      powershell -ExecutionPolicy Bypass -File .\wallpapers\New-Wallpapers.ps1
#>
param(
    [int]$Width  = 3840,
    [int]$Height = 2160,
    [string]$OutDir = $PSScriptRoot
)
Add-Type -AssemblyName System.Drawing
if (-not ('AuroraPainter' -as [type])) {
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;

public static class AuroraPainter
{
    // glows: rows of {cx, cy, rx, ry, r, g, b, strength} in 0..1 space (colour 0..255)
    public static Bitmap Paint(int w, int h, double[][] glows, double[] top, double[] bottom, double vignette, int seed)
    {
        Bitmap bmp = new Bitmap(w, h, PixelFormat.Format32bppArgb);
        BitmapData data = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.WriteOnly, PixelFormat.Format32bppArgb);
        byte[] buf = new byte[data.Stride * h];
        Random rnd = new Random(seed);
        for (int y = 0; y < h; y++)
        {
            double fy = (double)y / h;
            double br = top[0] + (bottom[0] - top[0]) * fy;
            double bg = top[1] + (bottom[1] - top[1]) * fy;
            double bb = top[2] + (bottom[2] - top[2]) * fy;
            int row = y * data.Stride;
            for (int x = 0; x < w; x++)
            {
                double fx = (double)x / w;
                double r = br, g = bg, b = bb;
                for (int i = 0; i < glows.Length; i++)
                {
                    double[] gl = glows[i];
                    double dx = (fx - gl[0]) / gl[2];
                    double dy = (fy - gl[1]) / gl[3];
                    double a = gl[7] * Math.Exp(-(dx * dx + dy * dy) * 2.2);
                    // screen-style blend keeps highlights soft
                    r += (gl[4] - r) * a; g += (gl[5] - g) * a; b += (gl[6] - b) * a;
                }
                // elliptical vignette
                double vx = (fx - 0.5) * 1.15, vy = (fy - 0.5) * 1.35;
                double v = 1.0 - vignette * Math.Min(1.0, (vx * vx + vy * vy) * 1.6);
                r *= v; g *= v; b *= v;
                // triangular dither + faint film grain
                double n = (rnd.NextDouble() + rnd.NextDouble() - 1.0) * 1.6;
                int o = row + x * 4;
                buf[o]     = Clamp(b + n);
                buf[o + 1] = Clamp(g + n);
                buf[o + 2] = Clamp(r + n);
                buf[o + 3] = 255;
            }
        }
        Marshal.Copy(buf, 0, data.Scan0, buf.Length);
        bmp.UnlockBits(data);
        return bmp;
    }
    static byte Clamp(double v) { return (byte)(v < 0 ? 0 : v > 255 ? 255 : Math.Round(v)); }
}
'@
}

function New-Wallpaper {
    param([string]$File, [double[][]]$Glows, [bool]$Rings, [double[]]$RingCenter)
    $bmp = [AuroraPainter]::Paint($Width, $Height, $Glows, @(11, 12, 19), @(5, 6, 10), 0.55, 42)
    if ($Rings) {
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.SmoothingMode = 'AntiAlias'
        $cx = $Width * $RingCenter[0]; $cy = $Height * $RingCenter[1]
        for ($i = 1; $i -le 7; $i++) {
            $r = $Height * (0.12 + 0.085 * $i)
            $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb([int](30 - 3.5 * $i), 210, 215, 255), [float]($Width / 1920))
            $g.DrawEllipse($pen, [float]($cx - $r), [float]($cy - $r), [float](2 * $r), [float](2 * $r))
            $pen.Dispose()
        }
        $g.Dispose()
    }
    $bmp.Save($File, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "Saved $File"
}

# palette (r, g, b)
#   indigo 99,102,241  violet 139,92,246  teal 45,212,191  blue 56,120,255  rose 236,72,153
# glow row: cx, cy, rx, ry, r, g, b, strength

# Desktop: calm aurora on the right, left side kept dark for icons
New-Wallpaper -File (Join-Path $OutDir 'desktop-obsidian-aurora.png') -Rings $true -RingCenter @(0.68, 0.55) -Glows @(
    [double[]](0.72, 0.50, 0.30, 0.45,  70,  72, 200, 0.55),
    [double[]](0.88, 0.28, 0.18, 0.28, 139,  92, 246, 0.50),
    [double[]](0.60, 0.82, 0.20, 0.22,  45, 190, 175, 0.35),
    [double[]](0.70, 0.52, 0.07, 0.12,  80, 130, 255, 0.45)
)

# Lock screen: horizon glow rising from the bottom (clock sits top-centre)
New-Wallpaper -File (Join-Path $OutDir 'lockscreen-obsidian-horizon.png') -Rings $false -RingCenter @(0.5, 0.5) -Glows @(
    [double[]](0.50, 1.08, 0.60, 0.42,  80,  84, 220, 0.70),
    [double[]](0.32, 0.98, 0.28, 0.28, 139,  92, 246, 0.55),
    [double[]](0.72, 1.00, 0.26, 0.26,  45, 190, 175, 0.45),
    [double[]](0.50, 0.93, 0.22, 0.08, 236,  72, 153, 0.22)
)
