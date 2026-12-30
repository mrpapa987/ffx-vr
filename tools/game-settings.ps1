# game-settings.ps1
#
# Switches the game's own render settings (GameSetting.ini in Documents) between
# a VR profile and your original flat-screen settings. The headset gets
# 2496x1404 per eye, so 4K with 8x MSAA only costs GPU time - twice, for two
# eyes - and starves the frame rate in heavy battles.
#
#   -Profile vr     Resolution=2560*1440, MSAA=4, and a ScreenMode that can show that size (below)
#   -Profile flat   restore GameSetting.ini.flat-backup (made the first time vr is applied), and fps60.ini from
#                   fps60.ini.flat-backup when -Fps ever made one (CFG-MENU=0 is kept when it was set: below; PERF-002
#                   goes back to what the backup has, as it is a VR setting only)
#   -Fps <n>        (vr only, optional) also set fps= in FFX-60fps's fps60.ini next to FFX.exe (60..240, a multiple of
#                   30; e.g. -Fps 90 with Virtual Desktop at 90 Hz), CFG-MENU=0 under [rows] (FFX-60fps's own rows in
#                   the game's Config page start too early under Fahrenheit and close the game at startup; its settings
#                   stay in fps60.ini) and PERF-002=0 under [rows] (0.3.0-alpha.1: with it on, FFX-60fps takes the
#                   headset's frame pacing for a slow PC and steps the rate down, 90 to 60). Only those three lines change
#                   (CFG-MENU=0 and PERF-002=0 are added when they are not there: paths.ps1 Set-FfxvrFps60CfgMenuOff and
#                   Set-FfxvrFps60Perf002Off), the file is otherwise kept byte for byte; a backup is made the first time.
#                   Without -Fps the file is not touched.
#   -Width/-Height/-Msaa   override the vr numbers, e.g. -Width 3200 -Height 1800 -Msaa 4
#   -ScreenMode auto|fullscreen|borderless|window   (vr only; default auto)
#   -Desktop <W>x<H>   (vr only, optional) the desktop size the game will run on when it is not the size now: for
#                   run-ffx.ps1 -Desktop 2560x1440, which sets the desktop to it for each run (desktop-res.ps1). The check
#                   below then uses that size, once the display is seen to list it.
#
# ScreenMode (crash-1440): the game's SM_FULLSCREEN is a display mode change to exactly Width x Height. A size your
# display does not list cannot be shown that way (the official launcher offers only listed sizes). SM_BORDERLESS never
# changes the display mode: the game renders a Width x Height window at the top left of the desktop. But neither helped
# with a size other than the desktop's (below).
#   auto        the desktop's own size keeps the ScreenMode you have (SM_BORDERLESS when the file has none)
#   fullscreen  SM_FULLSCREEN;  borderless: SM_BORDERLESS;  window: SM_WINDOW (a window with a title bar)
#
# The desktop's size (perf-docs, 23 Nov 2026): the game at 2560x1440 on a 4K desktop crashed at startup (0xC0000409,
# about 5 s in, before any headset start), in SM_FULLSCREEN and in SM_BORDERLESS alike; with the DESKTOP set to
# 2560x1440 (a custom resolution in NVIDIA Control Panel) it ran. The cause (res-fix, 28 Nov 2026) is the game's own: its
# Esc menu, built at the title, formats the label of the Resolution's entry in the display's mode list into 12 bytes, and a
# Resolution the display does not list has no entry, so the label is made from whatever lies before the list and overruns
# the buffer. The mod's res-fix (FFX VR from that build on) patches that label at launch, so a size the display does not
# list is now written in SM_BORDERLESS (or SM_WINDOW) up to the desktop's size, with a note: it relies on the fix (the game
# started without the mod would still crash at the title). SM_FULLSCREEN still needs a size the display lists (it changes
# the display mode to exactly that size); -Force writes it anyway. The custom resolution stays the fallback: add the size
# (NVIDIA Control Panel > Display > Change resolution > Customize, or your display's settings) and it is listed, with the
# desktop at 4K or set to it (run-ffx.ps1 -Desktop <size>, and the same -Desktop here; desktop-res, 28 Nov 2026).
#
# Close the game and its launcher first: they write GameSetting.ini themselves.
#
# Run with:
#   powershell -ExecutionPolicy Bypass -File .\tools\game-settings.ps1 -Profile vr

param(
    [ValidateSet('vr', 'flat')] [string]$Profile = 'vr',
    [int]$Width = 2560, [int]$Height = 1440, [int]$Msaa = 4,
    [ValidateSet('auto', 'fullscreen', 'borderless', 'window')] [string]$ScreenMode = 'auto',
    [switch]$Force,
    [int]$Fps = 0,          # 0 = leave fps60.ini alone
    [string]$Desktop = ''   # '' = the desktop's current size
)

. (Join-Path $PSScriptRoot 'paths.ps1')      # helpers only; the game folder isn't needed here
Assert-FfxvrGameClosed 'GameSetting.ini' $FfxvrRootExes

$docs = [Environment]::GetFolderPath('MyDocuments')
$dir  = Join-Path $docs 'SQUARE ENIX\FINAL FANTASY X&X-2 HD Remaster'
$ini  = Join-Path $dir 'GameSetting.ini'
$bak  = Join-Path $dir 'GameSetting.ini.flat-backup'
if (-not (Test-Path -LiteralPath $ini)) { Write-Host "No $ini"; exit 1 }

# The primary display's modes, as the game's mode change sees them (EnumDisplaySettings, 32 bits per pixel; the game's
# window opens at 0,0, on the primary display), and the desktop's current size. $null when they cannot be read.
function Get-FfxvrDisplayModes {
    try {
        if (-not ('FfxvrDisplayModes' -as [type])) {
            Add-Type -TypeDefinition @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class FfxvrDisplayModes {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct DEVMODE {
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmDeviceName;
        public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra; public int dmFields;
        public int dmPositionX, dmPositionY, dmDisplayOrientation, dmDisplayFixedOutput;
        public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate;
        [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string dmFormName;
        public short dmLogPixels; public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency;
        public int dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight;
    }
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool EnumDisplaySettingsW(string dev, int mode, ref DEVMODE dm);
    static DEVMODE New() { DEVMODE d = new DEVMODE(); d.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE)); return d; }
    public static int[] Current() { DEVMODE d = New(); return EnumDisplaySettingsW(null, -1, ref d) ? new int[] { d.dmPelsWidth, d.dmPelsHeight } : null; }
    public static string[] Modes() {
        List<string> r = new List<string>(); DEVMODE d = New();
        for (int i = 0; i < 4096 && EnumDisplaySettingsW(null, i, ref d); i++) {
            string s = d.dmPelsWidth + "x" + d.dmPelsHeight;
            if (d.dmBitsPerPel == 32 && !r.Contains(s)) r.Add(s);
            d = New();
        }
        return r.ToArray();
    }
}
'@
        }
        $cur = [FfxvrDisplayModes]::Current(); $modes = [FfxvrDisplayModes]::Modes()
        if ($null -eq $cur -or $modes.Count -eq 0) { return $null }
        return @{ Width = $cur[0]; Height = $cur[1]; Modes = $modes }
    }
    catch { return $null }
}

# FFX-60fps's fps60.ini (next to FFX.exe) and its backup; the game folder is looked up only when it is needed.
# Its bytes are read and written as ISO-8859-1, which maps every byte to one character and back, so the file stays byte
# for byte what it was outside the one fps= line (any 8-bit encoding, a BOM, CRLF); UTF-16 is refused.
$latin1 = [Text.Encoding]::GetEncoding(28591)
function Get-FfxvrFpsIni { $g = Find-FfxvrGame; if (-not $g) { return $null }; return (Join-Path $g 'fps60.ini') }

if ($Profile -eq 'flat') {
    if (-not (Test-Path -LiteralPath $bak)) { Write-Host "No backup at $bak - nothing to restore"; exit 1 }
    Copy-Item -LiteralPath $bak -Destination $ini -Force
    Write-Host "Restored flat-screen settings from $bak"
    $fini = Get-FfxvrFpsIni
    if ($fini -and (Test-Path -LiteralPath "$fini.flat-backup")) {   # only when -Fps made one
        # CFG-MENU=0 is not a VR setting: with FFX-60fps's Config-page rows on, the game closes at startup under Fahrenheit
        # whatever the profile. So when it is off now and the backup has it on, it stays off (the one line, as -Fps sets it).
        # PERF-002=0 is a VR setting (on a monitor its step-down does what it is meant to), so it comes back as the backup has it.
        $was = Read-FfxvrFps60Ini $fini
        $wasOff = ($null -ne $was.Text) -and ((Get-FfxvrFps60CfgMenu $was.Text).State -eq 'off')
        Copy-Item -LiteralPath "$fini.flat-backup" -Destination $fini -Force
        Write-Host "Restored $fini from its backup"
        if ($wasOff) {
            $now = Read-FfxvrFps60Ini $fini
            if ($null -ne $now.Text -and -not $now.Utf16) {
                $keep = Set-FfxvrFps60CfgMenuOff $now.Text
                if ($keep.Changed) {
                    [IO.File]::WriteAllBytes($fini, $latin1.GetBytes($keep.Text))
                    Write-Host 'fps60.ini: kept CFG-MENU=0 under [rows] (with it on, the game closes at startup under Fahrenheit)'
                }
            }
        }
    }
}
else {
    # -Fps: checked before anything is written (a refusal leaves both files alone)
    $fini = $null; $ftext = $null
    if ($Fps -ne 0) {
        if ($Fps -lt 60 -or $Fps -gt 240 -or $Fps % 30 -ne 0) { Write-Warning "-Fps ${Fps}: FFX-60fps takes 60..240 in steps of 30. Nothing written."; exit 1 }
        $fini = Get-FfxvrFpsIni
        if (-not $fini -or -not (Test-Path -LiteralPath $fini)) { Write-Warning "-Fps: no fps60.ini next to FFX.exe$(if ($fini) { " ($fini)" }) (is FFX-60fps installed? tools\build-fps60.ps1). Nothing written."; exit 1 }
        $fb = [IO.File]::ReadAllBytes($fini)
        if ($fb.Length -ge 2 -and (($fb[0] -eq 0xFF -and $fb[1] -eq 0xFE) -or ($fb[0] -eq 0xFE -and $fb[1] -eq 0xFF))) { Write-Warning "-Fps: $fini is UTF-16; not edited. Nothing written."; exit 1 }
        $ftext = $latin1.GetString($fb)
        if (-not [regex]::IsMatch($ftext, '(?mi)^fps[ \t]*=[ \t]*\d+')) { Write-Warning "-Fps: no fps= line in $fini. Nothing written."; exit 1 }
    }
    $text = "$(Get-Content -LiteralPath $ini -Raw)"
    # The ScreenMode to write. Decided before anything is written, so a refusal leaves the file (and the backup) alone.
    $disp = Get-FfxvrDisplayModes
    $size = "${Width}x${Height}"
    $m = [regex]::Match($text, '(?mi)^ScreenMode[ \t]*=[ \t]*([^\r\n]*)')
    $have = if ($m.Success) { $m.Groups[1].Value.Trim() } else { '' }
    if ($null -eq $disp) { Write-Warning "Could not read the display's modes: a fullscreen size cannot be checked." }
    else {
        $l = @($disp.Modes | Where-Object { $_ -match '^(\d+)x(\d+)$' -and [int]$matches[1] * 9 -eq [int]$matches[2] * 16 })
        Write-Host "Display: desktop $($disp.Width)x$($disp.Height); 16:9 fullscreen sizes it lists: $($l -join ', ')"
    }
    if ($Desktop) {   # desktop-res: the size run-ffx -Desktop gives the desktop for the run, checked in place of the current one
        if ($Desktop -match '^\s*(\d{3,5})\s*[xX*]\s*(\d{3,5})\s*$') { $dsk = "$([int]$matches[1])x$([int]$matches[2])" }
        else { Write-Warning "-Desktop '$Desktop' is not a size like 2560x1440. Nothing written."; exit 1 }
        if ($null -eq $disp -or $disp.Modes -notcontains $dsk) {
            Write-Warning "-Desktop ${dsk}: the display does not list it$(if ($null -eq $disp) { ' (its modes could not be read)' }), so run-ffx.ps1 -Desktop cannot set it. .\tools\desktop-res.ps1 $dsk says how to add it. Nothing written."
            exit 1
        }
        Write-Host "Desktop: checked as $dsk, the size run-ffx.ps1 -Desktop $dsk sets while the game runs (it is $($disp.Width)x$($disp.Height) now)"
        $disp.Width = [int]($dsk -split 'x')[0]; $disp.Height = [int]($dsk -split 'x')[1]
    }
    $atDesktop = $null -ne $disp -and $Width -eq $disp.Width -and $Height -eq $disp.Height
    $listed = $null -ne $disp -and $disp.Modes -contains $size
    $want = switch ($ScreenMode) {
        'fullscreen' { 'SM_FULLSCREEN' }
        'borderless' { 'SM_BORDERLESS' }
        'window'     { 'SM_WINDOW' }
        default      { if ($atDesktop -and $have -ne '') { $have } else { 'SM_BORDERLESS' } }
    }
    if ($want -eq 'SM_FULLSCREEN' -and -not $listed -and -not $atDesktop) {
        if (-not $Force) {
            Write-Warning "$size is not a fullscreen size this display lists$(if ($null -eq $disp) { ' (could not be checked)' }): SM_FULLSCREEN cannot show it. Use -ScreenMode borderless (or auto), a listed size, or -Force. Nothing written."
            exit 1
        }
        Write-Warning "-Force: writing SM_FULLSCREEN at $size, which this display does not list."
    }
    if ($want -ne 'SM_FULLSCREEN' -and $null -ne $disp -and ($Width -gt $disp.Width -or $Height -gt $disp.Height)) {
        Write-Warning "$size is larger than the desktop ($($disp.Width)x$($disp.Height)): the game's window would run off the screen. Nothing written."
        exit 1
    }
    if ($ScreenMode -eq 'auto' -and $want -ne $have -and -not $atDesktop) { Write-Host "ScreenMode: $size is not the desktop's size, so SM_BORDERLESS (no display mode change; the game's window at the top left of the desktop)" }
    if (-not $listed -and $want -ne 'SM_FULLSCREEN') {   # res-fix: an unlisted Resolution relies on the mod's patch of the game's Esc-menu label
        Write-Host "Note: $size is not a mode this display lists$(if ($null -eq $disp) { ' (its modes could not be read)' }). The game itself crashes at the title with such a Resolution (its Esc menu's resolution label, 0xC0000409); FFX VR's res-fix patches that at launch (its log says 'res: the Esc menu's resolution label call 0x6FCCFD ... now calls our stub'). Started without the mod, or if it ever crashes there, add $size as a custom resolution so the display lists it (docs\setup.md), or use a listed size."
    }

    if (-not (Test-Path -LiteralPath $bak)) { Copy-Item -LiteralPath $ini -Destination $bak; Write-Host "Backed up original to $bak" }
    # A key that is not in the file is not added (its format is the game's); say so, so a missing key cannot pass silently
    # (fix-render review N6). F8's "game renders WxH" line shows what the game actually used.
    $missing = @()
    foreach ($key in 'Resolution', 'MSAA', 'ScreenMode') {
        if (-not [regex]::IsMatch($text, "(?mi)^$key[ \t]*=")) {
            $missing += $key
            Write-Warning "$key= is not in $ini - not changed. Set it once in the game's launcher (FFX&X-2_LAUNCHER.exe), then run this again."
        }
    }
    # [^\r\n]*, not .*$: '.' also eats the CR of a CRLF line. Keys match case-insensitively.
    $text = [regex]::Replace($text, '(?mi)^Resolution[ \t]*=[^\r\n]*', "Resolution=$Width*$Height")
    $text = [regex]::Replace($text, '(?mi)^MSAA[ \t]*=[^\r\n]*', "MSAA=$Msaa")
    $text = [regex]::Replace($text, '(?mi)^ScreenMode[ \t]*=[^\r\n]*', "ScreenMode=$want")
    # Write it back in the encoding it came in: Get-Content honours a BOM, but 5.1's Set-Content
    # would otherwise write ANSI.
    $b = [IO.File]::ReadAllBytes($ini)
    $enc = @{}
    if     ($b.Length -ge 2 -and $b[0] -eq 0xFF -and $b[1] -eq 0xFE)                     { $enc = @{ Encoding = 'Unicode' } }
    elseif ($b.Length -ge 2 -and $b[0] -eq 0xFE -and $b[1] -eq 0xFF)                     { $enc = @{ Encoding = 'BigEndianUnicode' } }
    elseif ($b.Length -ge 3 -and $b[0] -eq 0xEF -and $b[1] -eq 0xBB -and $b[2] -eq 0xBF) { $enc = @{ Encoding = 'UTF8' } }
    Set-Content -LiteralPath $ini -Value $text -NoNewline @enc
    $set = @()
    if ($missing -notcontains 'Resolution') { $set += "Resolution=$Width*$Height" }
    if ($missing -notcontains 'MSAA') { $set += "MSAA=$Msaa" }
    if ($missing -notcontains 'ScreenMode') { $set += "ScreenMode=$want" }
    if ($set.Count -eq 0) { $msg = "VR profile: nothing changed (none of the keys is in $ini)" }
    else {
        $msg = "VR profile: $($set -join ' ')"
        if ($missing.Count -gt 0) { $msg += " (not set: $($missing -join ', '))" }
    }
    Write-Host $msg
    if ($Fps -ne 0) {   # the one fps= line (the first) and the CFG-MENU and PERF-002 lines under [rows], nothing else; the backup the first time
        $re = New-Object System.Text.RegularExpressions.Regex('(?mi)^(fps[ \t]*=[ \t]*)\d+')
        $fnew = $re.Replace($ftext, ('${1}' + $Fps), 1)
        $fpsSame = $fnew -ceq $ftext
        $fcm = Set-FfxvrFps60CfgMenuOff $fnew   # (paths.ps1: changes or adds that one line; the rest stays byte for byte)
        $fnew = $fcm.Text
        $fp2 = Set-FfxvrFps60Perf002Off $fnew   # (the same, for PERF-002)
        $fnew = $fp2.Text
        if ($fnew -ceq $ftext) { Write-Host "fps60.ini: fps=$Fps, CFG-MENU=0 and PERF-002=0 already" }
        else {
            if (-not (Test-Path -LiteralPath "$fini.flat-backup")) { Copy-Item -LiteralPath $fini -Destination "$fini.flat-backup"; Write-Host "Backed up $fini to $fini.flat-backup" }
            [IO.File]::WriteAllBytes($fini, $latin1.GetBytes($fnew))
            if ($fpsSame) { Write-Host "fps60.ini: fps=$Fps already" }
            else { Write-Host "fps60.ini: fps=$Fps (set the game's V-Sync off above 60, and Virtual Desktop to the same rate)" }
            if ($fcm.Changed) { Write-Host "fps60.ini: CFG-MENU=0 under [rows] (FFX-60fps's rows leave the game's Config page: with them on, the game closes at startup under Fahrenheit; its settings stay in fps60.ini)" }
            if ($fp2.Changed) { Write-Host "fps60.ini: PERF-002=0 under [rows] (FFX-60fps keeps fps=${Fps} - with PERF-002 on it takes the headset's frame pacing for a slow PC and steps the rate down)" }
        }
    }
}
Get-Content -LiteralPath $ini | Where-Object { $_ -match '^(Resolution|MSAA|HDAO|PostAA|VSync|ScreenMode)=' }
