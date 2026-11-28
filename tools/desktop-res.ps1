# desktop-res.ps1
#
# Switches the Windows desktop of the primary display (or -Display) to another mode, e.g. 2560x1440 on a 4K monitor,
# and back. The game at 2560x1440 needs the desktop at 2560x1440 too (on a 4K desktop it crashed at startup: see
# game-settings.ps1); this does the switch NVIDIA Control Panel's custom resolution was used for by hand.
#
#   (no size)          list the displays, their current and saved (registry) modes, their scale, and the sizes and
#                      refresh rates the display offers. Changes nothing.
#   2560x1440          apply that size TEMPORARILY, at the highest refresh rate the display offers at it (-Hz picks
#                      one), and hold it until you press Enter (or close the window). Nothing is saved.
#   2560x1440 -Persist save it as the desktop's mode (Windows Settings' way: it stays after a restart). Back with
#                      -Persist and your usual size, e.g. 3840x2160 -Persist, or in Windows' display settings.
#   -Restore           put back the saved (registry) mode, e.g. after a temporary mode another script left on.
#   -NoWait            (for scripts) apply the temporary mode and return; it lasts as long as the calling PowerShell
#                      process. run-ffx.ps1 -Desktop 2560x1440 uses it. On its own (powershell -File) the mode would end
#                      with the process, at once.
#   -Display 2         another display (\\.\DISPLAY2, as listed); default: the primary one, where the game opens.
#
# Only a mode the display lists is applied (EnumDisplaySettingsEx, 32 bits per pixel). When the size is not listed (an
# NVIDIA custom resolution that is gone, say), this says so, with the steps to add it back, and tries nothing else.
#
# Temporary (CDS_FULLSCREEN): Microsoft's ChangeDisplaySettingsEx page says only "The mode is temporary in nature. If you
# change to and from another desktop, this mode will not be reset." That Windows puts the saved mode back when the process
# that set the temporary mode exits is observed behaviour, not documented: ReactOS's tests against Windows (CORE-11358)
# and Wine's explorer.exe do so, and Windows remembers only the LAST process that changed the mode (a later change by
# another program, temporary or not, takes that over). So run-ffx.ps1 restores explicitly when the game has closed, and
# the revert at exit is only the backstop for a script that is killed. "Change to and from another desktop" (Ctrl+Alt+Del,
# Win+L, a UAC prompt) may also end it while the game runs.
#
# Scale (DPI): Windows keeps a scale per display and resolution, so the 2560x1440 desktop gets its own (the one you last
# chose at that size, or Windows' recommended one for it), not the 175 % of 4K. This prints the display's effective scale
# before and after. A temporary mode does not move or resize windows (the window manager leaves them for the program to
# restore); a -Persist change does, like a change in Settings. Other displays keep their modes; their position is printed
# before and after.
#
# Run with:
#   powershell -ExecutionPolicy Bypass -File .\tools\desktop-res.ps1                      (list)
#   powershell -ExecutionPolicy Bypass -File .\tools\desktop-res.ps1 2560x1440            (temporary; Enter restores)
#   powershell -ExecutionPolicy Bypass -File .\tools\desktop-res.ps1 2560x1440 -Persist
#   powershell -ExecutionPolicy Bypass -File .\tools\desktop-res.ps1 -Restore
#
# Exit code: 0 done, 2 already in that mode (nothing changed), 1 refused or failed (nothing changed).

param(
    [Parameter(Position = 0)] [string]$Size = '',
    [int]$Hz = 0,
    [string]$Display = '',
    [switch]$Persist,
    [switch]$Restore,
    [switch]$NoWait
)

function Fail([string]$msg) { Write-Host "ERROR: $msg"; Write-Host 'Nothing was changed.'; exit 1 }

if ($Restore -and ($Size -or $Persist)) { Fail '-Restore takes no size and no -Persist.' }
$W = 0; $H = 0
if ($Size) {
    if ($Size -match '^\s*(\d{3,5})\s*[xX*]\s*(\d{3,5})\s*$') { $W = [int]$matches[1]; $H = [int]$matches[2] }
    else { Fail "'$Size' is not a size like 2560x1440." }
}
if ($Hz -lt 0) { Fail '-Hz must be a refresh rate, e.g. 120.' }

# user32's display API. Every field of DEVMODEW (220 bytes) and DISPLAY_DEVICEW (840 bytes) has a fixed size and no
# pointer, so the layout is the same in 32- and 64-bit PowerShell; checked below before anything is called.
if (-not ('FfxvrDesktopRes' -as [type])) {
    try {
        Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class FfxvrDesktopRes {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct DEVMODE {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
        public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra; public int dmFields;
        public int dmPositionX, dmPositionY, dmDisplayOrientation, dmDisplayFixedOutput;
        public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
        public short dmLogPixels; public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency;
        public int dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
    }
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    public struct DISPLAY_DEVICE {
        public int cb;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string DeviceName;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceString;
        public int StateFlags;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceID;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 128)] public string DeviceKey;
    }
    [StructLayout(LayoutKind.Sequential)] public struct POINT { public int x, y; }
    public class Mode { public int W, H, Hz; }
    public class Disp { public string Name, Adapter, Monitor; public bool Primary; public int W, H, Hz, X, Y, RW, RH, RHz, Dpi; }

    const int ENUM_CURRENT_SETTINGS = -1, ENUM_REGISTRY_SETTINGS = -2;
    const int DM_BITSPERPEL = 0x40000, DM_PELSWIDTH = 0x80000, DM_PELSHEIGHT = 0x100000, DM_DISPLAYFREQUENCY = 0x400000;
    const int DM_INTERLACED = 2, CDS_TEST = 2;
    const int DISPLAY_DEVICE_ATTACHED_TO_DESKTOP = 1, DISPLAY_DEVICE_PRIMARY_DEVICE = 4;
    public const int CDS_UPDATEREGISTRY = 1, CDS_FULLSCREEN = 4, NOT_LISTED = -100;

    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "EnumDisplaySettingsExW")]
    static extern bool EnumDisplaySettingsEx(string dev, int mode, ref DEVMODE dm, int flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsExW")]
    static extern int ChangeDisplaySettingsEx(string dev, ref DEVMODE dm, IntPtr hwnd, int flags, IntPtr lparam);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsExW")]
    static extern int ChangeDisplaySettingsExNull(string dev, IntPtr dm, IntPtr hwnd, int flags, IntPtr lparam);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "EnumDisplayDevicesW")]
    static extern bool EnumDisplayDevices(string dev, int i, ref DISPLAY_DEVICE dd, int flags);
    [DllImport("user32.dll")] static extern IntPtr MonitorFromPoint(POINT pt, int flags);
    [DllImport("user32.dll")] static extern IntPtr SetThreadDpiAwarenessContext(IntPtr ctx);
    [DllImport("shcore.dll")] static extern int GetDpiForMonitor(IntPtr mon, int type, out int dpiX, out int dpiY);

    public static int DevModeSize() { return Marshal.SizeOf(typeof(DEVMODE)); }
    public static int DisplayDeviceSize() { return Marshal.SizeOf(typeof(DISPLAY_DEVICE)); }
    static DEVMODE NewDm() { DEVMODE d = new DEVMODE(); d.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE)); return d; }
    static DISPLAY_DEVICE NewDd() { DISPLAY_DEVICE d = new DISPLAY_DEVICE(); d.cb = Marshal.SizeOf(typeof(DISPLAY_DEVICE)); return d; }

    // The effective scale of the display at (x, y), as a per-monitor-aware program sees it (96 = 100 %); 0 if unknown
    // (before Windows 10 1607, or the call failed). Only this thread's awareness is changed, and put back.
    public static int Dpi(int x, int y) {
        IntPtr old = IntPtr.Zero;
        try { old = SetThreadDpiAwarenessContext(new IntPtr(-4)); } catch (EntryPointNotFoundException) { return 0; }
        try {
            POINT p; p.x = x; p.y = y;
            IntPtr mon = MonitorFromPoint(p, 0);
            int dx, dy;
            if (mon == IntPtr.Zero || GetDpiForMonitor(mon, 0, out dx, out dy) != 0) return 0;
            return dx;
        }
        catch (DllNotFoundException) { return 0; }
        catch (EntryPointNotFoundException) { return 0; }
        finally { if (old != IntPtr.Zero) SetThreadDpiAwarenessContext(old); }
    }

    public static Disp[] Displays() {
        List<Disp> r = new List<Disp>();
        DISPLAY_DEVICE dd = NewDd();
        for (int i = 0; i < 64 && EnumDisplayDevices(null, i, ref dd, 0); i++, dd = NewDd()) {
            if ((dd.StateFlags & DISPLAY_DEVICE_ATTACHED_TO_DESKTOP) == 0) continue;
            Disp d = new Disp(); d.Name = dd.DeviceName; d.Adapter = dd.DeviceString;
            d.Primary = (dd.StateFlags & DISPLAY_DEVICE_PRIMARY_DEVICE) != 0;
            DISPLAY_DEVICE mon = NewDd();
            d.Monitor = EnumDisplayDevices(dd.DeviceName, 0, ref mon, 0) ? mon.DeviceString : "";
            DEVMODE c = NewDm();
            if (EnumDisplaySettingsEx(dd.DeviceName, ENUM_CURRENT_SETTINGS, ref c, 0)) {
                d.W = c.dmPelsWidth; d.H = c.dmPelsHeight; d.Hz = c.dmDisplayFrequency; d.X = c.dmPositionX; d.Y = c.dmPositionY;
                d.Dpi = Dpi(d.X + d.W / 2, d.Y + d.H / 2);
            }
            DEVMODE g = NewDm();
            if (EnumDisplaySettingsEx(dd.DeviceName, ENUM_REGISTRY_SETTINGS, ref g, 0)) { d.RW = g.dmPelsWidth; d.RH = g.dmPelsHeight; d.RHz = g.dmDisplayFrequency; }
            r.Add(d);
        }
        return r.ToArray();
    }

    // The modes the display offers with its monitor (flags 0: Windows' list, which an NVIDIA custom resolution joins):
    // 32 bits per pixel, not interlaced, one entry per size and rate.
    public static Mode[] Modes(string dev) {
        List<Mode> r = new List<Mode>(); DEVMODE d = NewDm();
        for (int i = 0; i < 100000 && EnumDisplaySettingsEx(dev, i, ref d, 0); i++, d = NewDm()) {
            if (d.dmBitsPerPel != 32 || (d.dmDisplayFlags & DM_INTERLACED) != 0) continue;
            bool seen = false;
            foreach (Mode m in r) if (m.W == d.dmPelsWidth && m.H == d.dmPelsHeight && m.Hz == d.dmDisplayFrequency) { seen = true; break; }
            if (seen) continue;
            Mode n = new Mode(); n.W = d.dmPelsWidth; n.H = d.dmPelsHeight; n.Hz = d.dmDisplayFrequency; r.Add(n);
        }
        return r.ToArray();
    }

    // Applies a listed mode: the DEVMODE Windows itself enumerated for it (the Remarks of ChangeDisplaySettingsEx ask
    // for that), only its size, depth and rate fields marked, so the display's position is not touched. Tested first
    // (CDS_TEST). Returns a DISP_CHANGE_* code, or NOT_LISTED.
    public static int Apply(string dev, int w, int h, int hz, int flags) {
        DEVMODE d = NewDm();
        for (int i = 0; i < 100000 && EnumDisplaySettingsEx(dev, i, ref d, 0); i++, d = NewDm()) {
            if (d.dmBitsPerPel != 32 || (d.dmDisplayFlags & DM_INTERLACED) != 0) continue;
            if (d.dmPelsWidth != w || d.dmPelsHeight != h || d.dmDisplayFrequency != hz) continue;
            d.dmFields = DM_BITSPERPEL | DM_PELSWIDTH | DM_PELSHEIGHT | DM_DISPLAYFREQUENCY;
            int t = ChangeDisplaySettingsEx(dev, ref d, IntPtr.Zero, CDS_TEST, IntPtr.Zero);
            if (t != 0) return t;
            return ChangeDisplaySettingsEx(dev, ref d, IntPtr.Zero, flags, IntPtr.Zero);
        }
        return NOT_LISTED;
    }

    // The saved (registry) mode, as Microsoft's page says: a NULL DEVMODE and flags 0 (for this display only).
    public static int Reset(string dev) { return ChangeDisplaySettingsExNull(dev, IntPtr.Zero, IntPtr.Zero, 0, IntPtr.Zero); }
}
'@ -ErrorAction Stop
    }
    catch { Fail "the display API could not be loaded: $($_.Exception.Message)" }
}
if ([FfxvrDesktopRes]::DevModeSize() -ne 220 -or [FfxvrDesktopRes]::DisplayDeviceSize() -ne 840) {
    Fail "unexpected structure sizes (DEVMODE $([FfxvrDesktopRes]::DevModeSize()), DISPLAY_DEVICE $([FfxvrDesktopRes]::DisplayDeviceSize())): not calling the display API."
}

$codes = @{ 0 = 'DISP_CHANGE_SUCCESSFUL'; 1 = 'DISP_CHANGE_RESTART (a restart is needed)'; -1 = 'DISP_CHANGE_FAILED (the driver refused it)';
            -2 = 'DISP_CHANGE_BADMODE (not supported)'; -3 = 'DISP_CHANGE_NOTUPDATED (the registry could not be written)';
            -4 = 'DISP_CHANGE_BADFLAGS'; -5 = 'DISP_CHANGE_BADPARAM'; -6 = 'DISP_CHANGE_BADDUALVIEW' }
function Get-Code([int]$c) { if ($codes.ContainsKey($c)) { return $codes[$c] }; return "code $c" }
function Get-Scale($d) { if ($d.Dpi -gt 0) { return "$([math]::Round($d.Dpi * 100.0 / 96))" + ' %' }; return 'scale unknown' }
function Show-Displays([string]$title) {
    Write-Host $title
    foreach ($x in @([FfxvrDesktopRes]::Displays())) {
        $p = if ($x.Primary) { ' (primary)' } else { '' }
        $mon = if ($x.Monitor) { "$($x.Monitor), " } else { '' }
        Write-Host ("  {0}{1}: {2}x{3} at {4} Hz, position {5},{6}, {7}; saved mode {8}x{9} at {10} Hz  ({11}{12})" -f `
            $x.Name, $p, $x.W, $x.H, $x.Hz, $x.X, $x.Y, (Get-Scale $x), $x.RW, $x.RH, $x.RHz, $mon, $x.Adapter)
    }
}
function Get-Disp([string]$name) { return @([FfxvrDesktopRes]::Displays()) | Where-Object { $_.Name -eq $name } | Select-Object -First 1 }

# The display: -Display (a number or \\.\DISPLAYn), else the primary one
$all = @([FfxvrDesktopRes]::Displays())
if ($all.Count -eq 0) { Fail 'no display attached to the desktop was found.' }
if ($Display) {
    $want = if ($Display -match '^\d+$') { '\\.\DISPLAY' + $Display } else { $Display }
    $d = $all | Where-Object { $_.Name -eq $want } | Select-Object -First 1
    if (-not $d) { Fail "no display $want is attached; these are: $(($all | ForEach-Object { $_.Name }) -join ', ')." }
}
else {
    $d = $all | Where-Object { $_.Primary } | Select-Object -First 1
    if (-not $d) { $d = $all[0] }
}
$dev = $d.Name
$modes = @([FfxvrDesktopRes]::Modes($dev))

if ($Restore) {
    Show-Displays 'Before:'
    $r = [FfxvrDesktopRes]::Reset($dev)
    if ($r -ne 0) { Write-Host "ERROR: putting back the saved mode of $dev failed: $(Get-Code $r)"; exit 1 }
    Start-Sleep -Milliseconds 1500
    Show-Displays 'After (the saved mode):'
    exit 0
}

if (-not $Size) {
    Show-Displays 'Displays:'
    Write-Host ''
    Write-Host "Sizes $dev offers (refresh rates in Hz):"
    $sizes = @($modes | Sort-Object @{ Expression = { $_.W * 100000 + $_.H } } -Descending | ForEach-Object { "$($_.W)x$($_.H)" } | Select-Object -Unique)
    foreach ($s in $sizes) {
        $hzs = @($modes | Where-Object { "$($_.W)x$($_.H)" -eq $s } | Sort-Object Hz -Descending | ForEach-Object { $_.Hz })
        Write-Host ("  {0,-11} {1}" -f $s, ($hzs -join ', '))
    }
    Write-Host ''
    Write-Host 'Apply one for now with: .\tools\desktop-res.ps1 2560x1440   (or -Persist to keep it)'
    exit 0
}

# The size: listed or not (nothing else is tried), and the rate
$at = @($modes | Where-Object { $_.W -eq $W -and $_.H -eq $H } | Sort-Object Hz -Descending)
if ($at.Count -eq 0) {
    $l = @($modes | Where-Object { $_.W * 9 -eq $_.H * 16 } | Sort-Object W -Descending | ForEach-Object { "$($_.W)x$($_.H)" } | Select-Object -Unique)
    Write-Host "${W}x${H} is not a mode $dev offers (its 16:9 sizes: $($l -join ', ')). Nothing was changed."
    Write-Host ''
    Write-Host 'If you had added it as an NVIDIA custom resolution, it is gone (a driver update or a display reconnect can'
    Write-Host 'drop it; docs\setup.md, "When the custom resolution does not stay"). To add it back:'
    Write-Host '  1. NVIDIA Control Panel > Display > Change resolution > Customize...'
    Write-Host '  2. Tick "Enable resolutions not exposed by the display", then Create Custom Resolution...'
    Write-Host "  3. Horizontal pixels $W, Vertical lines $H, Refresh rate 60 (or your monitor's rate), Test,"
    Write-Host '     and answer Yes when it asks whether to save it. Then OK (the desktop does not have to stay at it).'
    Write-Host '  4. Run this again: the size is then listed.'
    Write-Host '(DSR, in Manage 3D settings, can keep custom resolutions from being offered: turn it off if they do not appear.)'
    exit 1
}
Write-Host "$dev offers ${W}x${H} at: $(($at | ForEach-Object { "$($_.Hz) Hz" }) -join ', ')"
if ($Hz -gt 0) {
    if (-not ($at | Where-Object { $_.Hz -eq $Hz })) { Fail "${W}x${H} is not offered at $Hz Hz." }
    $rate = $Hz
}
else { $rate = $at[0].Hz }

$cur = $d.W -eq $W -and $d.H -eq $H -and ($Hz -eq 0 -or $d.Hz -eq $Hz)
$saved = $d.RW -eq $W -and $d.RH -eq $H -and ($Hz -eq 0 -or $d.RHz -eq $Hz)
if ($cur -and (-not $Persist -or $saved)) {
    Write-Host "$dev is already at ${W}x${H} ($($d.Hz) Hz$(if ($saved) { ', its saved mode' } else { ', a temporary mode' })). Nothing changed."
    exit 2
}

Show-Displays 'Before:'
$flags = if ($Persist) { [FfxvrDesktopRes]::CDS_UPDATEREGISTRY } else { [FfxvrDesktopRes]::CDS_FULLSCREEN }
$r = [FfxvrDesktopRes]::Apply($dev, $W, $H, $rate, $flags)
if ($r -ne 0 -and -not ($Persist -and $r -eq 1)) { Fail "Windows refused ${W}x${H} at $rate Hz on ${dev}: $(Get-Code $r)." }
Start-Sleep -Milliseconds 1500    # the scale and the other displays' positions settle after the change
Show-Displays 'After:'
$after = Get-Disp $dev
if ($after -and $d.Dpi -gt 0 -and $after.Dpi -gt 0 -and $after.Dpi -ne $d.Dpi) {
    Write-Host "Scale on ${dev}: $(Get-Scale $d) at $($d.W)x$($d.H), $(Get-Scale $after) at ${W}x${H} (Windows keeps one per resolution)."
}

if ($Persist) {
    if ($r -eq 1) { Write-Host "Saved ${W}x${H} at $rate Hz as the mode of $dev; Windows says a restart is needed for it." }
    else { Write-Host "Saved: $dev stays at ${W}x${H} ($rate Hz), also after a restart. Back with: .\tools\desktop-res.ps1 $($d.RW)x$($d.RH) -Persist" }
    exit 0
}
if ($NoWait) {
    Write-Host "Temporary: $dev at ${W}x${H} ($rate Hz) while this PowerShell process runs (or until -Restore)."
    exit 0
}
try {
    Write-Host ''
    Read-Host "Temporary: $dev at ${W}x${H} ($rate Hz). Press Enter to put the saved mode back (closing this window does too)" | Out-Null
}
finally {
    $r = [FfxvrDesktopRes]::Reset($dev)
    if ($r -eq 0) { Write-Host "Put back the saved mode of $dev." } else { Write-Host "WARNING: putting back the saved mode failed ($(Get-Code $r)); it goes back when this window closes." }
}
exit 0
