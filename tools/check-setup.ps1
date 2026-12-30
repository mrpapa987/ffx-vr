# check-setup.ps1 - ships in the FFX VR release zip (tools\check-setup.ps1; "Check setup.cmd" at the zip's root runs it).
#
# READ-ONLY: it changes nothing in the game, Windows or your settings. It looks for the setup problems testers have hit and
# prints a PASS / WARN / FAIL / INFO list, a one-line fix under each problem, and a summary. The same text is saved as
# logs\setup-check-<date>.txt next to run-ffx.ps1's run logs (the only file it saves; reading the display's modes compiles a
# small helper into %TEMP%, as game-settings.ps1 does), so it can go with a bug report.
# install-mod.ps1 runs it at the end of an install.
#
# What it checks: not running as administrator; this folder (no [ or ], extracted, outside the game folder); the game folder
# and its Steam build; Fahrenheit (where it is: tools\paths.ps1 Find-FfxvrFh; bin\fhstage0.exe, its version: 1.0.x or 1.1.x,
# an alpha is a FAIL, 1.0.x gets a note that 1.1.0 is recommended; the usual extraction mistakes; its mod manager left
# open); what Fahrenheit 1.0 / 1.1 needs installed (the .NET 11
# runtime and the Visual C++ Redistributable: x86 a FAIL when missing, x64 a WARN); the 32-bit OpenXR runtime and implicit
# API layers; the installed mod (files, version against this zip, the load order, where its settings are and whether the old
# ffxvr.ini was moved, diagnostics left on); Fahrenheit's newest session log and FFX VR's (a hook that could not be
# installed) and its newest crash log; FFX-60fps (found or not, fps=, CFG-MENU, PERF-002, its
# dbghelp.dll loader); GameSetting.ini (V-Sync, the resolution); the Virtual Desktop Streamer; RivaTuner (RTSS) running,
# and Special K running or its SpecialK32.dll in the game folder (an INFO line is always printed, found or not; a
# Special K DLL in the game folder under another name is not detected); the PC's game controllers (GitHub #4: one that
# is not an Xbox-style XInput pad may be the one the game reads); and how the last run-ffx.ps1 run ended.
# What comes from the last run's logs (a hook that could not be installed, a crash in FFX-60fps) says so with the time,
# and is a WARN instead of a FAIL when the installer runs this: only a new run can clear it.
#
#   -FromInstaller   (install-mod.ps1) a shorter header; the exit code is the number of FAIL lines (0 = none)
#   -NoSave          do not write logs\setup-check-*.txt
#   -DefineOnly      define the functions and return (the unit test dot-sources the script this way and replaces the
#                    Windows-only ones: Test-CsAdmin, Get-CsRegValue, Get-CsRegValues, Get-CsProgramFilesX86,
#                    Get-CsProgramFiles64, Get-CsDocuments, Get-CsProcessNames, Get-CsDisplay, Get-CsGameControllers;
#                    paths.ps1's Get-FfxvrDotnetRegistered and Get-FfxvrVcRedistRaw)
#
# Run with (from the ffx-vr-<version> folder), or double-click "Check setup.cmd":
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\check-setup.ps1

param([switch]$FromInstaller, [switch]$NoSave, [switch]$DefineOnly)

$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'paths.ps1')

# FFX-60fps (review m5): the check cannot tell one FFX-60fps version from another, so it reports what is there. 21 Dec 2026:
# its startup crash under Fahrenheit (the testers' 0xC0000005) comes from its CFG-MENU row, on by default (tools\paths.ps1,
# above Get-FfxvrFps60CfgMenu); CFG-MENU=0 under [rows] in fps60.ini avoids it, so that line is checked (read only: the
# file is never written here). The developer ran FFX-60fps 0.13 that way with FFX VR on 20 Dec 2026. 0.3.0-alpha.1: its
# PERF-002 row is checked the same way (on by default; in VR it steps the rate down wrongly), PASS off, WARN otherwise.
$CsFps60Note = "optional; tested with FFX-60fps 0.13 and CFG-MENU=0 and PERF-002=0 under [rows] in its fps60.ini (README.md, section 3)"
$CsSteamAppId = '359870'   # FINAL FANTASY X/X-2 HD Remaster

# ---------------------------------------------------------------- the Windows-only calls (replaced by the unit test)
function Test-CsAdmin {   # $true / $false; $null when it cannot be told
    try {
        $p = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
        return [bool]$p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    } catch { return $null }
}
function Get-CsRegValue([string]$Key, [string]$Name) {   # one registry value, $null when absent or unreadable
    try { $v = Get-ItemProperty -LiteralPath $Key -Name $Name -ErrorAction Stop; return $v.$Name } catch { return $null }
}
function Get-CsRegValues([string]$Key) {   # every value of a key as name -> data (ordered); $null when the key is absent
    try {
        $k = Get-Item -LiteralPath $Key -ErrorAction Stop
        $h = [ordered]@{}
        foreach ($n in $k.GetValueNames()) { $h[$n] = $k.GetValue($n) }
        return $h
    } catch { return $null }
}
function Get-CsProgramFilesX86 { return ${env:ProgramFiles(x86)} }
function Get-CsProgramFiles64 { return $env:ProgramW6432 }   # the 64-bit Program Files (in a 32-bit PowerShell too)
function Get-CsDocuments { try { return [Environment]::GetFolderPath('MyDocuments') } catch { return $null } }
function Get-CsProcessNames { return @(Get-Process -ErrorAction SilentlyContinue | ForEach-Object { $_.ProcessName }) }
# The primary display (game-settings.ps1's Get-FfxvrDisplayModes, taken from that file so the two never differ): @{ Width;
# Height; Modes } or $null.
function Get-CsDisplay {
    try {
        $gs = Join-Path $PSScriptRoot 'game-settings.ps1'
        if (-not (Test-Path -LiteralPath $gs)) { return $null }
        $tok = $null; $err = $null
        $ast = [System.Management.Automation.Language.Parser]::ParseFile($gs, [ref]$tok, [ref]$err)
        $fn = $ast.Find({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -eq 'Get-FfxvrDisplayModes' }, $true)
        if ($null -eq $fn) { return $null }
        . ([scriptblock]::Create($fn.Extent.Text))
        return (Get-FfxvrDisplayModes)
    } catch { return $null }
}

# The PC's game controllers as the game sees them (GitHub #4): every present, working HID collection with a joystick, gamepad
# or multi-axis usage (Generic Desktop 0x04 / 0x05 / 0x08: what DirectInput lists as a game controller, and the game takes as a
# pad), and the driving and flight ones (Simulation Controls 0x01 / 0x02 / 0x09 / 0x0A at the top, or a joystick whose OEM entry
# says yoke 0x10 or car controller 0x40: DirectInput types them 0x17 / 0x16, which FFX.exe never adds). XInput = "IG_" in its
# device id, the game's own test (FFX.exe asks WMI that, then makes an XInput pad object; any other becomes a DirectInput pad).
# One entry a device (its collections, by parent or by id, de-duplicated). Name: the OEM name Windows keeps for its VID / PID,
# else the bus-reported description (the parent's, then its own), else the parent's name unless generic ("USB Input Device"),
# else its own. Returns @(@{ Name; Id; Kind = xinput | dinput | sim; XInput; Vid; Pid }) (empty: none), or $null when they cannot
# be listed (no Get-PnpDevice and no CIM). Read only. (Review m4: names, the Bluetooth LE id form, duplicates, disabled devices,
# wheels and flight sticks.)
function Get-CsGameControllers {
    $devs = $null
    if (Get-Command Get-PnpDevice -ErrorAction SilentlyContinue) {
        try { $devs = @(Get-PnpDevice -PresentOnly -Class HIDClass -ErrorAction Stop) } catch { $devs = $null }
    }
    if ($null -eq $devs) {   # Windows without the PnpDevice module: CIM's Win32_PnPEntity
        try {
            $devs = @(Get-CimInstance -ClassName Win32_PnPEntity -Filter "PNPClass='HIDClass'" -ErrorAction Stop |
                      ForEach-Object { New-Object PSObject -Property @{ InstanceId = "$($_.PNPDeviceID)"; FriendlyName = "$($_.Name)"; CompatibleID = @($_.CompatibleID); Present = $_.Present; Status = "$($_.Status)" } })
        } catch { return $null }
    }
    $generic = '^(USB Input Device|HID-compliant (game controller|device|vendor-defined device)|Bluetooth HID Device|Bluetooth Low Energy GATT compliant HID device)$'
    $byKey = [ordered]@{}; $seen = @{}
    foreach ($d in $devs) {
        $id = "$($d.InstanceId)"
        if (-not $id -or $seen.ContainsKey($id)) { continue }
        $seen[$id] = 1
        if ($d.PSObject.Properties['Present'] -and $d.Present -eq $false) { continue }                       # not present
        if ($d.PSObject.Properties['Status'] -and "$($d.Status)" -and "$($d.Status)" -ne 'OK') { continue }   # disabled or not working: the game cannot open it
        $compat = $null
        if ($d.PSObject.Properties['CompatibleID']) { $compat = $d.CompatibleID }
        if ($null -eq $compat) { try { $compat = (Get-PnpDeviceProperty -InstanceId $id -KeyName 'DEVPKEY_Device_CompatibleIds' -ErrorAction Stop).Data } catch { $compat = $null } }
        $pad = @(@($compat) | Where-Object { "$_" -match '^HID_DEVICE_UP:0001_U:000[458]$' }).Count -gt 0
        $sim = @(@($compat) | Where-Object { "$_" -match '^HID_DEVICE_UP:0002_U:000[129A]$' }).Count -gt 0
        if (-not $pad -and -not $sim) { continue }
        $vid = if ($id -match '(?:VID_|VID&0002|VID&02)([0-9A-Fa-f]{4})') { $Matches[1].ToUpperInvariant() } else { '' }   # (USB, Bluetooth and Bluetooth LE forms)
        $prd = if ($id -match 'PID[_&]([0-9A-Fa-f]{4})') { $Matches[1].ToUpperInvariant() } else { '' }
        $name = ''
        if ($vid -and $prd) {
            foreach ($root in 'HKCU:\System\CurrentControlSet\Control\MediaProperties\PrivateProperties\Joystick\OEM', 'HKLM:\SYSTEM\CurrentControlSet\Control\MediaProperties\PrivateProperties\Joystick\OEM') {
                $oem = $root + '\VID_' + $vid + '&PID_' + $prd
                if (-not $name) { $name = "$(Get-CsRegValue $oem 'OEMName')".Trim() }
                if (-not $sim) {   # the OEM entry's flags (JOYREGHWSETTINGS.dwFlags): JOY_HWS_ISYOKE 0x10, JOY_HWS_ISCARCTRL 0x40
                    $od = @(Get-CsRegValue $oem 'OEMData')   # (a REG_BINARY comes back as its bytes; both flags are in the first one)
                    if ($od.Count -ge 4 -and $null -ne $od[0]) { try { if (([int]$od[0] -band 0x50) -ne 0) { $sim = $true } } catch { } }
                }
            }
        }
        $par = $null
        try { $par = "$((Get-PnpDeviceProperty -InstanceId $id -KeyName 'DEVPKEY_Device_Parent' -ErrorAction Stop).Data)" } catch { $par = $null }
        foreach ($who in @($par, $id)) {
            if ($name -or -not $who) { continue }
            try { $name = "$((Get-PnpDeviceProperty -InstanceId $who -KeyName 'DEVPKEY_Device_BusReportedDeviceDesc' -ErrorAction Stop).Data)".Trim() } catch { $name = '' }
            if ($name -match $generic) { $name = '' }
        }
        if (-not $name -and $par) {
            try { $name = "$((Get-PnpDevice -InstanceId $par -ErrorAction Stop).FriendlyName)".Trim() } catch { $name = '' }
            if ($name -match $generic) { $name = '' }
        }
        if (-not $name) { $name = "$($d.FriendlyName)".Trim() }
        if (-not $name) { $name = 'unnamed' }
        $xi = $id -match 'IG_'
        $key = if ($par) { $par } else { ($id -replace '&COL[0-9A-Fa-f]{2}', '') -replace '&[0-9A-Fa-f]{4}$', '' }   # one entry a device, not a collection
        if ($byKey.Contains($key)) {
            $e = $byKey[$key]
            if ($xi) { $e.XInput = $true }
            if ($sim) { $e.Sim = $true }
            continue
        }
        $byKey[$key] = New-Object PSObject -Property @{ Name = $name; Id = $id; XInput = $xi; Sim = $sim; Vid = $vid; Pid = $prd }
    }
    $out = @()
    foreach ($e in $byKey.Values) {
        $kind = if ($e.XInput) { 'xinput' } elseif ($e.Sim) { 'sim' } else { 'dinput' }
        $out += New-Object PSObject -Property @{ Name = $e.Name; Id = $e.Id; Kind = $kind; XInput = $e.XInput; Vid = $e.Vid; Pid = $e.Pid }
    }
    return ,$out
}

# ---------------------------------------------------------------- results
$script:CsLines = New-Object System.Collections.Generic.List[string]
$script:CsCount = @{ PASS = 0; WARN = 0; FAIL = 0; INFO = 0 }
function Write-CsLine([string]$Text) { Write-Host $Text; $script:CsLines.Add($Text) }
function Write-CsSection([string]$Name) { Write-CsLine ''; Write-CsLine "[$Name]" }
# One result: PASS / WARN / FAIL / INFO, what was checked, what was found, and (not for PASS) the fix in one line.
function Add-CsResult([string]$Level, [string]$What, [string]$Text, [string]$Fix = '', [string]$Note = '') {
    $script:CsCount[$Level]++
    $line = '  {0,-4}  {1,-20} {2}' -f $Level, $What, $Text
    if ($Level -eq 'FAIL' -or $Level -eq 'WARN') {
        $c = if ($Level -eq 'FAIL') { 'Red' } else { 'Yellow' }
        Write-Host $line -ForegroundColor $c; $script:CsLines.Add($line)
    } else { Write-CsLine $line }
    if ($Fix) { Write-CsLine ('        fix: ' + $Fix) }
    if ($Note) { Write-CsLine ('        note: ' + $Note) }
}

# A file's first (or, with -Tail, last) $Max bytes as Latin-1 text (one char per byte: an ASCII or UTF-16 needle can be
# searched for in it).
function Read-CsLatin1([string]$Path, [int]$Max = 4194304, [switch]$Tail) {
    $fs = New-Object IO.FileStream($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)   # (a running run-ffx still has its log open)
    try {
        $n = [int][Math]::Min([int64]$Max, $fs.Length); $b = New-Object byte[] $n; $r = 0
        if ($Tail) { [void]$fs.Seek(-[int64]$n, [IO.SeekOrigin]::End) }
        while ($r -lt $n) { $k = $fs.Read($b, $r, $n - $r); if ($k -le 0) { break }; $r += $k }
        return [Text.Encoding]::GetEncoding(28591).GetString($b, 0, $r)
    } finally { $fs.Dispose() }
}
# An OpenXR API layer's DLL machine type (Get-FfxvrPeMachine), from its manifest's api_layer.library_path (relative to the
# manifest's folder when not absolute); $null when it cannot be told.
function Get-CsLayerMachine([string]$Manifest) {
    try {
        $lib = "$(([IO.File]::ReadAllText($Manifest) | ConvertFrom-Json).api_layer.library_path)"
        if (-not $lib) { return $null }
        if (-not [IO.Path]::IsPathRooted($lib)) { $lib = [IO.Path]::Combine([IO.Path]::GetDirectoryName($Manifest), $lib) }
        return (Get-FfxvrPeMachine $lib)
    } catch { return $null }
}
# Is this dbghelp.dll FFX-60fps's loader? It names fps60_ffx.dll as UTF-16 text (build-fps60.ps1's test).
function Test-CsFps60Loader([string]$Path) {
    try {
        $l1 = [Text.Encoding]::GetEncoding(28591)
        $needle = $l1.GetString([Text.Encoding]::Unicode.GetBytes('fps60_ffx.dll'))
        return ((Read-CsLatin1 $Path).IndexOf($needle, [StringComparison]::OrdinalIgnoreCase) -ge 0)
    } catch { return $false }
}
# "Version" of an ffxvr.manifest.json, without the "+<commit>" the SDK may add; $null when unreadable.
function Get-CsManifestVersion([string]$Path) {
    try {
        if (-not (Test-Path -LiteralPath $Path)) { return $null }
        $v = "$(([IO.File]::ReadAllText($Path) | ConvertFrom-Json).Version)"
        if (-not $v) { return $null }
        return ($v -split '\+')[0].Trim()
    } catch { return $null }
}
function Get-CsSha256([string]$Path) { try { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant() } catch { return $null } }
# key=value lines of an ini as a hashtable (keys lower case; the last one wins; ; and # start comments).
function Read-CsIni([string]$Path) {
    $h = @{}
    try { $text = [IO.File]::ReadAllText($Path) } catch { return $null }
    foreach ($raw in ($text -split "`n")) {
        $line = $raw.Trim(); $eq = $line.IndexOf('=')
        if ($line.Length -eq 0 -or $line[0] -eq ';' -or $line[0] -eq '#' -or $line[0] -eq '[' -or $eq -lt 1) { continue }
        $h[$line.Substring(0, $eq).Trim().ToLowerInvariant()] = $line.Substring($eq + 1).Trim()
    }
    return $h
}
function Test-CsUnder([string]$Path, [string]$Dir) {   # $Path is $Dir or inside it (case-insensitive, either slash)
    if (-not $Path -or -not $Dir) { return $false }
    $p = ($Path -replace '/', '\').TrimEnd('\') + '\'; $d = ($Dir -replace '/', '\').TrimEnd('\') + '\'
    return $p.StartsWith($d, [StringComparison]::OrdinalIgnoreCase)
}

# ---------------------------------------------------------------- the checks
function Invoke-FfxvrSetupCheck {
    $here = $FfxvrRepo
    $fixInstall = 'double-click Install.cmd (or: powershell -ExecutionPolicy Bypass -File .\tools\install-mod.ps1)'

    # -------- this folder
    Write-CsSection 'This folder'
    $adm = Test-CsAdmin
    if ($adm -eq $true) { Add-CsResult WARN 'Administrator' 'this window runs as administrator' 'run the game and the tools normally, not "Run as administrator": Fahrenheit''s compatibility guide says it does not work as administrator and is not supported that way, and a game started from here would be elevated too' }
    elseif ($adm -eq $false) { Add-CsResult PASS 'Administrator' 'not elevated' }
    else { Add-CsResult INFO 'Administrator' 'could not be checked here' }
    if ($here -match '[\[\]]') {
        Add-CsResult WARN 'Folder name' "$here has [ or ] in it" 'move the ffx-vr folder to a path without [ or ] (Windows PowerShell may refuse to run scripts there)'
    } else { Add-CsResult PASS 'Folder name' $here }
    # Explorer runs a file opened inside a zip from a copy in %TEMP%\Temp1_<zip name>.zip\ (without the rest of the zip)
    if ($here -match '\.zip(\\|/|$)') {
        Add-CsResult FAIL 'Extracted' 'this runs from inside the zip' 'right-click the zip > Extract All, to Documents say, then run it from the extracted ffx-vr folder'
    } elseif ((Test-CsUnder $here $(if ($env:TEMP) { try { [IO.Path]::GetFullPath($env:TEMP) } catch { $env:TEMP } })) -or $here -match '\\AppData\\Local\\Temp\\') {
        Add-CsResult WARN 'Extracted' 'this folder is in the temporary folder (Windows may clean it out)' 'extract the zip to Documents, say, and run it from there'
    } else { Add-CsResult PASS 'Extracted' 'not inside a zip or Temp' }
    $zipMod = Join-Path $here 'mod\ffxvr'
    $isZip = Test-Path -LiteralPath $zipMod
    if ($isZip) {
        $miss = @('ffxvr.dll', 'ffxvr.pdb', 'ffxvr_native.dll', 'ffxvr_native.pdb', 'openxr_loader.dll', 'ffxvr.manifest.json') | Where-Object { -not (Test-Path -LiteralPath (Join-Path $zipMod $_)) }
        if ($miss) { Add-CsResult FAIL 'Zip contents' ('mod\ffxvr\ lacks ' + ($miss -join ', ')) 'extract the whole zip again (an antivirus may have removed a DLL: check its quarantine)' }
        else { Add-CsResult PASS 'Zip contents' 'mod\ffxvr\ is complete' }
    } else { Add-CsResult INFO 'Zip contents' 'no mod\ffxvr\ here (a source checkout, not a release zip): the installed mod is not compared with it' }

    # -------- the game
    Write-CsSection 'Game'
    $game = Find-FfxvrGame
    if (-not $game) {
        Add-CsResult FAIL 'Game folder' "not found ($FfxvrGameName with FFX.exe)" "create tools\paths.local.ps1 with the line `$FfxvrGameOverride = '<your game folder>' (README.md, section 4)"
    } else {
        try { $game = (Get-Item -LiteralPath $game -Force).FullName.TrimEnd('\', '/') } catch { }   # one spelling (FFXVR_GAME_DIR may have / or ..)
        $how = if (Test-FfxvrGame $env:FFXVR_GAME_DIR) { 'from FFXVR_GAME_DIR' } elseif (Test-FfxvrGame $FfxvrGameOverride) { 'from tools\paths.local.ps1' } else { 'found through Steam' }
        Add-CsResult PASS 'Game folder' "$game ($how)"
        Add-CsResult PASS 'FFX.exe' 'present'
        if (Test-CsUnder $here $game) { Add-CsResult WARN 'Zip location' 'the ffx-vr folder is inside the game folder' 'move it out (to Documents, say): the installer copies the mod into the game folder itself' }
        if ($game -match '\\Program Files( \(x86\))?\\') { Add-CsResult INFO 'Game location' 'under Program Files: writing there may need permissions; a Steam library on another drive avoids that' }
        $acf = $null
        try { $acf = [IO.Path]::Combine((Split-Path (Split-Path $game)), "appmanifest_$CsSteamAppId.acf") } catch { }
        if ($acf -and (Test-Path -LiteralPath $acf)) {
            $t = ''; try { $t = [IO.File]::ReadAllText($acf) } catch { }
            $b = [regex]::Match($t, '"buildid"\s+"(\d+)"'); $u = [regex]::Match($t, '"LastUpdated"\s+"(\d+)"')
            $when = ''
            if ($u.Success) { try { $when = ', updated ' + [DateTimeOffset]::FromUnixTimeSeconds([int64]$u.Groups[1].Value).ToLocalTime().ToString('yyyy-MM-dd') } catch { } }
            if ($b.Success) { Add-CsResult INFO 'Steam build' ("build id $($b.Groups[1].Value)$when") } else { Add-CsResult INFO 'Steam build' 'the app manifest has no build id' }
        } else { Add-CsResult INFO 'Steam build' 'not readable (no Steam app manifest beside the game folder)' }
    }

    # -------- Fahrenheit
    # Where it is: tools\paths.ps1 Find-FfxvrFh (FFXVR_FH_DIR, $FfxvrFhOverride in tools\paths.local.ps1, else
    # <game>\fahrenheit). $fh stays $null when there is none to look at: the sections below that need it say so.
    Write-CsSection 'Fahrenheit'
    $procs = Get-CsProcessNames
    $fhOk = $false; $fh = $null
    $fhAt = Find-FfxvrFh $game
    if ($fhAt.Error) {
        Add-CsResult FAIL 'Fahrenheit folder' $fhAt.Error 'correct that setting so that it names the folder with Fahrenheit''s bin folder in it, or remove it to use <game>\fahrenheit'
    } elseif (-not $fhAt.Dir) {
        Add-CsResult INFO 'Fahrenheit' 'not checked: no game folder'
    } else {
        $fh = $fhAt.Dir; $bin = Join-Path $fh 'bin'
        $s0 = Join-Path $bin 'fhstage0.exe'
        if ($fhAt.Found) {
            $fhOk = $true
            try { $fh = (Get-Item -LiteralPath $fh -Force).FullName.TrimEnd('\', '/'); $bin = Join-Path $fh 'bin'; $s0 = Join-Path $bin 'fhstage0.exe' } catch { }
            $from = if ($fhAt.Override) { "from $($fhAt.Source)" } else { 'in the game folder' }
            Add-CsResult PASS 'Fahrenheit folder' "$fh ($from)"
            Add-CsResult PASS 'fhstage0.exe' "$s0"
            if (-not (Test-Path -LiteralPath (Join-Path $bin 'fhstage1.dll'))) { $fhOk = $false; Add-CsResult FAIL 'fhstage1.dll' "missing from $bin" "extract the whole $FfxvrFhZip again (README.md, section 2)" }
            # The version policy (paths.ps1 Get-FfxvrFhVerdict): 1.0.x and 1.1.x pass; an alpha (or anything below 1.0.0)
            # fails; 1.2 and later is untested. On a 1.0.x, an INFO line says 1.1.0 is recommended and how to update (optional).
            $i = Get-FfxvrFhInfo $bin
            if ($null -eq $i) { Add-CsResult WARN 'Version' "fh.dll not found in $bin" "extract the whole $FfxvrFhZip again (README.md, section 2)" }
            elseif ($i.Verdict -eq 'old') {
                $fhOk = $false
                Add-CsResult FAIL 'Version' "$($i.Text): too old. This FFX VR needs Fahrenheit $FfxvrFhSeries ($FfxvrFhVersion recommended)" "update Fahrenheit to ${FfxvrFhVersion}: with the game closed delete $bin, extract $FfxvrFhZip into $fh\, then run Install.cmd again (your saves, settings and mods are kept; README.md, section 2)"
            } elseif ($i.Verdict -eq 'tested') { Add-CsResult PASS 'Version' "$($i.Text), a release FFX VR is tested with" }
            elseif ($i.Verdict -eq 'supported') { Add-CsResult PASS 'Version' "$($i.Text): a $FfxvrFhSeries build (FFX VR is tested with release v$FfxvrFhVersion, commit $($FfxvrFhCommit.Substring(0, 7)), and v1.0.0; Fahrenheit's hotfix releases stay compatible)" }
            elseif ($i.Verdict -eq 'untested') { Add-CsResult WARN 'Version' "$($i.Text): untested. FFX VR is tested with release v$FfxvrFhVersion (recommended) and v1.0.0" "install Fahrenheit $FfxvrFhVersion if the mod misbehaves (README.md, section 2)" }
            else { Add-CsResult WARN 'Version' 'fh.dll has no version that can be read' "install Fahrenheit $FfxvrFhVersion (README.md, section 2)" }
            # 0.3.0-alpha.1: Fahrenheit $FfxvrFhVersion is recommended, not required. On an earlier 1.x that passes (1.0.x), say
            # so with the update steps, as an INFO: nothing to fix.
            $fhRec = $FfxvrFhVersion -replace '\.\d+$', ''
            if ($i -and ($i.Verdict -eq 'tested' -or $i.Verdict -eq 'supported') -and -not $i.Version.StartsWith("$fhRec.")) {
                Add-CsResult INFO "Fahrenheit $FfxvrFhVersion" "recommended, not required: your $($i.Version) works. $FfxvrFhVersion is the release FFX VR is tested on now (it runs the game without Windows' debug heap, and its mod manager no longer leaves stray lines in mods\loadorder). To update (optional):"
                foreach ($l in @(Get-FfxvrFhUpdateSteps $fh)) { Write-CsLine "        $l" }
            }
        } else {
            # the usual mistakes: a folder named after the zip in between, bin straight in the game folder, files without bin
            $found = New-Object System.Collections.Generic.List[string]
            $cands = New-Object System.Collections.Generic.List[string]
            foreach ($d in @($game, $fh)) {
                $cands.Add((Join-Path $d 'fhstage0.exe')); $cands.Add((Join-Path $d 'bin\fhstage0.exe'))
                foreach ($c in @(Get-ChildItem -LiteralPath $d -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne 'mods' -and $_.Name -ne 'bin' })) {
                    $cands.Add((Join-Path $c.FullName 'bin\fhstage0.exe')); $cands.Add((Join-Path $c.FullName 'fhstage0.exe'))
                    $cands.Add((Join-Path $c.FullName 'fahrenheit\bin\fhstage0.exe'))
                }
            }
            foreach ($c in $cands) { if ((Test-Path -LiteralPath $c) -and -not $found.Contains($c)) { $found.Add($c) } }
            if ($found.Count -gt 0) {
                foreach ($f in $found) {
                    $rel = $f.Substring($game.TrimEnd('\', '/').Length).TrimStart('\', '/')
                    Add-CsResult FAIL 'fhstage0.exe' "in the wrong place: <game>\$rel" "move that bin folder so the file is <game>\fahrenheit\bin\fhstage0.exe (README.md, section 2)"
                }
            } else {
                Add-CsResult FAIL 'fhstage0.exe' "not found (expected $s0)" "install Fahrenheit ${FfxvrFhVersion}: extract $FfxvrFhZip into <game>\fahrenheit\ so that its bin folder becomes <game>\fahrenheit\bin (README.md, section 2)"
            }
        }
    }
    # Windows' "Run this program as an administrator" (the file's Properties > Compatibility; the small shield on its icon)
    # on FFX.exe or Fahrenheit's stage 0: Fahrenheit's compatibility guide says the game and Fahrenheit must never run as
    # administrator (it does not work). Windows keeps that choice as RUNASADMIN in the program's AppCompatFlags\Layers
    # value, for this user (HKCU) or for all users (HKLM). Read only.
    $elev = @()
    $progs = @()
    if ($game) { $progs += (Join-Path $game 'FFX.exe') }
    if ($fh) { $progs += (Join-Path $fh 'bin\fhstage0.exe') }
    foreach ($lk in @('HKCU:\Software\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers', 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\AppCompatFlags\Layers')) {
        $vals = Get-CsRegValues $lk
        if ($null -eq $vals) { continue }
        foreach ($n in $vals.Keys) {
            if (-not (@($progs | Where-Object { [string]::Equals("$n", $_, [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0)) { continue }
            if ("$($vals[$n])" -match '(?i)\bRUNASADMIN\b') { $elev += [IO.Path]::GetFileName("$n") }
        }
    }
    if ($elev.Count -gt 0) {
        Add-CsResult FAIL 'Run as admin' (((@($elev | Sort-Object -Unique)) -join ', ') + ' is set to run as administrator (Windows compatibility setting)') 'right-click it > Properties > Compatibility, untick "Run this program as an administrator" (also under "Change settings for all users"): Fahrenheit does not work as administrator'
    } elseif ($progs.Count -gt 0) { Add-CsResult PASS 'Run as admin' 'FFX.exe and Fahrenheit are not set to run as administrator' }
    # Fahrenheit's mod manager (1.0) writes mods\loadorder again when Play is pressed in it, from the list it read when it
    # started: Install.cmd refuses while it is open.
    if ($procs -contains 'fhmodmgr') { Add-CsResult WARN 'Mod manager' 'Fahrenheit''s mod manager (fhmodmgr.exe) is open' 'close it before you run Install.cmd: when you press Play in it, it writes the load order again from the list it read when it started. If you use it after an install: Mods > Refresh Installed Mods in it before Play' }

    # -------- what Fahrenheit 1.0 needs installed (paths.ps1 Get-FfxvrPrereqs, as install-mod.ps1 looks)
    Write-CsSection '.NET and Visual C++'
    foreach ($q in @(Get-FfxvrPrereqs (Get-CsProgramFilesX86) (Get-CsProgramFiles64))) {
        $wg = 'winget ' + (@($q.Winget) -join ' ')
        if ($q.State -eq 'ok') { Add-CsResult PASS $q.Short $q.Found }
        elseif ($q.State -eq 'unknown') { Add-CsResult INFO $q.Short 'could not be checked here (no Program Files folder, DOTNET_ROOT or registered location)' }
        elseif ($q.Required) { Add-CsResult FAIL $q.Short "$($q.Found) (the $($q.Name): the game is 32-bit, so Fahrenheit and its mods load through the x86 one; the x64 one does not count)" "Install.cmd can install it for you (it asks first); or yourself: $wg" }
        else { Add-CsResult WARN $q.Short "$($q.Found) (the $($q.Name))" "only Fahrenheit's own launcher and mod manager need it (Play.cmd works without it); Install.cmd can install it for you (it asks first); or yourself: $wg" }
    }

    # -------- OpenXR
    Write-CsSection 'OpenXR (32-bit)'
    $rt32 = Get-CsRegValue 'HKLM:\SOFTWARE\WOW6432Node\Khronos\OpenXR\1' 'ActiveRuntime'
    if (-not $rt32) {
        Add-CsResult FAIL 'Active runtime' 'none registered for 32-bit programs' 'in the Virtual Desktop Streamer on the PC, choose VDXR as the OpenXR runtime (or, experimental, set SteamVR as the OpenXR runtime in SteamVR''s settings)'
    } elseif ($rt32 -match 'virtualdesktop') {
        Add-CsResult PASS 'Active runtime' "VDXR ($rt32)"
    } elseif ($rt32 -match 'steamxr|steamvr') {
        Add-CsResult WARN 'Active runtime' "SteamVR ($rt32): experimental (the Steam Frame confirmed working by a tester; the Valve Index controllers untested; testers welcome)" 'Quest + Virtual Desktop (VDXR) is the tested setup; with SteamVR, please report how the controllers work and send the log'
    } else {
        Add-CsResult WARN 'Active runtime' "$rt32 (untested)" 'only VDXR (Virtual Desktop) is tested: choose it in the Virtual Desktop Streamer'
    }
    $layers = 0
    foreach ($key in @('HKLM:\SOFTWARE\WOW6432Node\Khronos\OpenXR\1\ApiLayers\Implicit', 'HKCU:\SOFTWARE\Khronos\OpenXR\1\ApiLayers\Implicit')) {
        $vals = Get-CsRegValues $key
        if ($null -eq $vals) { continue }
        foreach ($n in $vals.Keys) {
            $off = $false; try { $off = ([int64]$vals[$n]) -ne 0 } catch { }
            $hive = if ($key -like 'HKCU:*') { 'this user' } else { '32-bit' }
            # HKCU's list is shared by 32- and 64-bit programs: a layer whose DLL is 64-bit never loads into the 32-bit game
            $m = Get-CsLayerMachine $n
            if ($null -ne $m -and $m -ne 0x14C) { Add-CsResult INFO 'API layer' "$n (64-bit only: not loaded by the 32-bit game; $hive)"; continue }
            $layers++
            $tell = if ($null -eq $m) { '; 32- or 64-bit: could not tell' } else { '' }
            if ($off) { Add-CsResult INFO 'API layer' "$n (disabled; $hive)" }
            else { Add-CsResult WARN 'API layer' "$n (enabled; $hive$tell)" 'an implicit OpenXR layer loads into the game; if the headset fails to start or the game crashes, disable it in the tool that installed it' }
        }
    }
    if ($layers -eq 0) { Add-CsResult PASS 'API layers' 'no implicit 32-bit OpenXR layers registered' }

    # -------- the mod
    Write-CsSection 'FFX VR'
    if ($fh) {
        $mods = Join-Path $fh 'mods'; $dest = Join-Path $mods 'ffxvr'
        if (-not (Test-Path -LiteralPath $dest)) {
            Add-CsResult FAIL 'Installed' "not yet (no $dest; the mods folder is made by the installer)" $fixInstall
        } else {
            $need = @('ffxvr.dll', 'ffxvr_native.dll', 'openxr_loader.dll', 'ffxvr.manifest.json', 'ffxvr.deps.json', 'ffxvr.runtimeconfig.json')
            $miss = @($need | Where-Object { -not (Test-Path -LiteralPath (Join-Path $dest $_)) })
            if ($miss.Count -gt 0) { Add-CsResult FAIL 'Installed' ("$dest lacks " + ($miss -join ', ')) $fixInstall }
            else { Add-CsResult PASS 'Installed' "$dest (both DLLs)" }
            $iv = Get-CsManifestVersion (Join-Path $dest 'ffxvr.manifest.json')
            if ($isZip) {
                $zv = Get-CsManifestVersion (Join-Path $zipMod 'ffxvr.manifest.json')
                $same = $true
                foreach ($f in 'ffxvr.dll', 'ffxvr_native.dll') {
                    $a = Get-CsSha256 (Join-Path $zipMod $f); $b2 = Get-CsSha256 (Join-Path $dest $f)
                    if ($a -and $b2 -and $a -ne $b2) { $same = $false }
                }
                if (-not $iv) { Add-CsResult WARN 'Version' 'the installed version is not readable' $fixInstall }
                elseif ($zv -and $iv -ne $zv) { Add-CsResult WARN 'Version' "installed $iv, this zip is $zv" "$fixInstall to install this zip's" }
                elseif (-not $same) { Add-CsResult WARN 'Version' "installed $iv, but its DLLs differ from this zip's" $fixInstall }
                else { Add-CsResult PASS 'Version' "$iv, the same as this zip" }
            } elseif ($iv) { Add-CsResult INFO 'Version' "installed $iv" }
            # The load order, by the rule the installer writes it with (paths.ps1 Get-FfxvrLoadOrder; read as Fahrenheit
            # reads it, line by line, untrimmed): PASS only for a line that is exactly 'ffxvr', once, in a file without a
            # blank line (Fahrenheit 1.0 does not start with one). Anything else is a FAIL that Install.cmd puts right.
            $lo = Join-Path $mods 'loadorder'
            $fixLo = "$fixInstall, with Fahrenheit's mod manager closed"
            $loR = $null
            if (Test-Path -LiteralPath $lo) {
                try { $loR = Get-FfxvrLoadOrder ([IO.File]::ReadAllLines($ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($lo), $FfxvrUtf8)) 'ffxvr' } catch { $loR = $null }
            }
            if ($null -eq $loR -or -not $loR.Had) { Add-CsResult FAIL 'Load order' "'ffxvr' is not in mods\loadorder (Fahrenheit will not load the mod)" $fixLo }
            elseif ($loR.Blank) { Add-CsResult FAIL 'Load order' 'mods\loadorder has a blank line (Fahrenheit 1.0 does not start with one in the file)' "$fixLo (it takes the blank line out)" }
            elseif ($loR.Untidy) { Add-CsResult FAIL 'Load order' "the 'ffxvr' line in mods\loadorder is not exactly 'ffxvr' (spaces around it, other letter case, or there twice): Fahrenheit takes each line as it is" "$fixLo (it writes the line again)" }
            else { Add-CsResult PASS 'Load order' "'ffxvr' is in mods\loadorder" }
            # The settings (0.2.0-alpha.1): Fahrenheit's global state file for the mod, or the old ffxvr.ini until the mod's
            # next start moves it there (paths.ps1 Get-FfxvrSettingsFile, the mod's own rule). Read shared: the game may run.
            $sf = Get-FfxvrSettingsFile $fh
            $sfMig = ''
            if ($sf.Migrated.Count -gt 0) { $sfMig = '; moved there from ffxvr.ini (the old file is kept as mods\ffxvr\' + ($sf.Migrated -join ', ') + ')' }
            if ($sf.Error) { Add-CsResult WARN 'Settings' $sf.Error 'close whatever holds the file, then run Check setup.cmd again' }
            elseif ($sf.Kind -eq 'state') {
                $sfOld = ''; if ($sf.IniExists) { $sfOld = '; an old mods\ffxvr\ffxvr.ini is still there and is ignored' }
                Add-CsResult INFO 'Settings' ("in Fahrenheit's global state, $($sf.Where) ($($sf.StateKeys) keys)$sfMig$sfOld") '' 'change them in F8; edit that file by hand only with the game closed'
            }
            elseif ($sf.Kind -eq 'ini') { Add-CsResult INFO 'Settings' ("still in the old mods\ffxvr\ffxvr.ini ($($sf.IniKeys) keys): FFX VR moves them into Fahrenheit's global state ($($sf.Where)) at its next start, and renames the old file to ffxvr.ini.migrated") }
            elseif ($sf.Kind -eq 'damaged') { Add-CsResult WARN 'Settings' ("$($sf.Where) looks damaged (not a settings text): at its next start FFX VR keeps it as a .bad copy next to it and uses the defaults") 'nothing to do, unless you want the file: copy it somewhere else with the game closed' }
            else { Add-CsResult PASS 'Settings' ("none saved yet (the defaults); FFX VR keeps them in Fahrenheit's global state, $($sf.Where)$sfMig") }
            if (-not $sf.Error -and $sf.Text) {
                $on = @()
                try { $on = Get-FfxvrDiagOn $sf.Text } catch { }
                if ($on.Count -gt 0) { Add-CsResult WARN 'Diagnostics' ('on in the settings: ' + ($on -join ', ')) 'powershell -ExecutionPolicy Bypass -File .\tools\install-mod.ps1 -ResetLogging (big logs, slower frames)' }
                else { Add-CsResult PASS 'Diagnostics' 'all off' }
            }
            # the extras (0.2.0-alpha.1): read only, INFO either way. Where they are (0.2.0-alpha.2): Fahrenheit's state folder
            # for the mod (paths.ps1 Get-FfxvrPlayerData), or the mod folder for an older install until the mod moves them.
            $pd = Get-FfxvrPlayerData $fh
            $pdAt = "Fahrenheit's state folder, $($pd.StateDir)"
            $inState = @($pd.Packs | Where-Object { $_.Where -eq 'state' } | ForEach-Object { $_.Name })
            $inMod = @($pd.Packs | Where-Object { $_.Where -eq 'mod' } | ForEach-Object { $_.Name })
            if ($pd.Packs.Count -gt 0) {
                $own = @()
                if ($inState.Count -gt 0) { $own += ("in $pdAt\hands\: " + ($inState -join ', ')) }
                if ($inMod.Count -gt 0) { $own += ("still in the mod folder's hands\ (FFX VR moves them into the state folder at its next start): " + ($inMod -join ', ')) }
                if ($pd.Both.Count -gt 0) { $own += ('in both places (the state folder''s copy is used): ' + ($pd.Both -join ', ')) }
                Add-CsResult INFO 'Own hands' ("{0} pack(s) of your own; {1} (private: keep them on this PC; F8 > Hands > hand model picks one)" -f $pd.Packs.Count, ($own -join '; '))
            }
            else { Add-CsResult INFO 'Own hands' "none (optional: drag a character model .obj you own onto Make my hands.cmd; README.md, section 6). They go into $pdAt\hands\" }
            $fvd = @($pd.FvdState) + @($pd.FvdMod)
            if ($fvd.Count -gt 0) {
                $fdWhere = @()
                if ($pd.FvdState.Count -gt 0) { $fdWhere += ("$($pd.FvdState.Count) in " + $pdAt + "\$FfxvrFmvDepthDir\ (" + $(if ($pd.ManifestState) { 'manifest.json present' } else { 'NO manifest.json: convert again with Make 3D movies.cmd' }) + ')') }
                if ($pd.FvdMod.Count -gt 0) { $fdWhere += ("{0} still in the mod folder's $FfxvrFmvDepthDir\ (FFX VR moves the folder at its next start when the state folder has none; the state folder's file is used first)" -f $pd.FvdMod.Count) }
                Add-CsResult INFO '3D movies' ("{0} .fvd file(s), {1:N0} MB: {2} (F8 > Movies > `"Movies in 3D`" plays them; private: never share them)" -f $fvd.Count, (($fvd | Measure-Object -Property Length -Sum).Sum / 1MB), ($fdWhere -join '; '))
            }
            else { Add-CsResult INFO '3D movies' "no movie depth yet (optional: double-click Make 3D movies.cmd; README.md, section 6). It goes into $pdAt\$FfxvrFmvDepthDir\" }
            Add-CsResult INFO 'Your data' "settings, own hand packs and 3D movie data are in $pdAt (back it up: copy that folder; no FFX VR tool deletes it)"
        }
    } else { Add-CsResult INFO 'Installed' 'not checked: no Fahrenheit folder' }

    # -------- Fahrenheit's newest session log and FFX VR's in it: a hook that could not be installed. Fahrenheit 1.0 writes
    # logs\<session>\core.log and one log a module (ours: FFXVR.FFXVRModule.log); since 0.2.0-alpha.1 FFX VR's own
    # ffxvr_diag.log is there too (the FFXVR*.log filter below takes it as well). The session: the newest one in which FFX VR
    # ran (tools\paths.ps1 Get-FfxvrLogSession: Fahrenheit's mod manager and launcher make session folders of their own,
    # with a core.log but without our module log); with none, the newest core.log, as before. Its core\handles.cs logs
    # "MH_CreateHook() failed for <name> - <status>", "MH_EnableHook() failed for ...", "MH_RemoveHook() failed while
    # inserting ..." and "Late insertion rejected. (<address>, <name>)"; from 1.0 it applies every mod's hooks before its own
    # and stops at the first that fails. FFX VR's hook guard (src\managed\hook_guard.cs) logs "hook <name> NOT queued: ..."
    # and "hook guard: after Fahrenheit's commit these hook targets do not start with a jump (the hook is not in): ...".
    # These logs are the LAST RUN's: each line says so, with its time. Run by the installer (-FromInstaller) they are
    # WARN, not FAIL: only a new run can clear them, so they do not count against the install (the exit code is the
    # number of FAIL lines).
    Write-CsSection 'Fahrenheit logs'
    if ($fh) {
        $sessR = Get-FfxvrLogSession $fh
        $core = @()
        if ($sessR) { $core = @(Get-Item -LiteralPath (Join-Path $sessR.Dir 'core.log') -ErrorAction SilentlyContinue) }
        if ($core.Count -eq 0) {
            $core = @(Get-ChildItem -LiteralPath (Join-Path $fh 'logs') -Directory -ErrorAction SilentlyContinue |
                      ForEach-Object { Get-Item -LiteralPath (Join-Path $_.FullName 'core.log') -ErrorAction SilentlyContinue } |
                      Sort-Object LastWriteTime -Descending | Select-Object -First 1)
        }
        if ($core.Count -eq 0) { Add-CsResult INFO 'Hooks' 'no Fahrenheit session log yet (logs\<session>\core.log is written when the game runs through Fahrenheit 1.0)' }
        else {
            $sess = $core[0].Directory
            $run = "$($core[0].LastWriteTime.ToString('yyyy-MM-dd HH:mm')), session $($sess.Name)"
            $bad = 0
            $hl = 'FAIL'; if ($FromInstaller) { $hl = 'WARN' }
            $t = ''; try { $t = Read-CsLatin1 $core[0].FullName } catch { }
            $mh = [regex]::Matches($t, '(MH_(?:Create|Enable|Remove)Hook\(\) failed[^\r\n]*|Late insertion rejected[^\r\n]*)')
            if ($mh.Count -gt 0) {
                $bad++
                $first = $mh[0].Value.Trim(); if ($first.Length -gt 160) { $first = $first.Substring(0, 160) + '...' }
                $more = if ($mh.Count -gt 1) { " (and $($mh.Count - 1) more)" } else { '' }
                Add-CsResult $hl 'Hooks' "Fahrenheit could not install a hook into the game, in the last run's log ($run): `"$first`"$more" 'close other programs that change the game (to test: FFX-60fps moved out of the game folder, RivaTuner, Special K), start the game again with Play.cmd, and send this output and that run''s logs with a bug report' 'Fahrenheit stops at the first hook that fails, so some of its own (saves, file loading, its F7 and F8 windows) and FFX VR''s may be missing'
            }
            $t2 = ''
            foreach ($ml in @(Get-ChildItem -LiteralPath $sess.FullName -File -Filter 'FFXVR*.log' -ErrorAction SilentlyContinue | Where-Object { @($FfxvrModuleLog, $FfxvrDiagLog) -contains $_.Name })) { try { $t2 += (Read-CsLatin1 $ml.FullName) + "`n" } catch { } }
            $nq = [regex]::Matches($t2, 'hook ([^\r\n]*?) NOT queued: its first bytes are ([^\r\n,]*)')
            if ($nq.Count -gt 0) {
                $bad++
                $names = @($nq | ForEach-Object { "$($_.Groups[1].Value) (first bytes $($_.Groups[2].Value))" } | Sort-Object -Unique) -join '; '
                Add-CsResult $hl 'Hooks' "FFX VR did not install its hook on $names, in the last run's log ($run): the game's code there is not what it expects, so that feature is off" 'another program has changed the game''s code (FFX-60fps? to test, move it out of the game folder), or the game was updated: send this output and that run''s logs with a bug report'
            }
            $ni = [regex]::Match($t2, 'do not start with a jump \(the hook is not in\): ([^\r\n]*?)\. Fahrenheit stops')
            if ($ni.Success) {
                $bad++
                Add-CsResult $hl 'Hooks' "these hooks of FFX VR were not installed, in the last run's log ($run): $($ni.Groups[1].Value)" 'start the game again with Play.cmd; if it says so again, send this output and that run''s logs with a bug report' 'some of Fahrenheit''s own hooks (saves, file loading) may be missing too'
            }
            if ($bad -gt 0 -and $FromInstaller) { Write-CsLine '        note: that is the log of a run before this install, so it is a WARN here and does not count against the install. Start the game with Play.cmd, then Check setup.cmd reads the new run''s log' }
            $diagIn = Test-Path -LiteralPath (Join-Path $sess.FullName $FfxvrDiagLog)
            $sessNote = 'for a bug report, zip this whole folder (Play.cmd does: logs\run-*-fahrenheit-logs-*.zip)'
            if (-not $diagIn) { $sessNote += "; $FfxvrDiagLog is not in it (an FFX VR older than 0.2.0 writes it into the mod folder; otherwise the FFX VR log says why)" }
            Add-CsResult INFO 'Session logs' "$($sess.FullName) ($run)" '' $sessNote
            if ($bad -eq 0) {
                $all = [regex]::Match($t2, 'hook guard: all (\d+) hook targets')
                if ($all.Success) { Add-CsResult PASS 'Hooks' "no hook failures in the last run's log ($run); FFX VR's own check: all $($all.Groups[1].Value) of its start-up hooks are in" }
                else { Add-CsResult PASS 'Hooks' "no hook failures in the last run's log ($run; Fahrenheit's core.log)" }
            }
        }
        # Fahrenheit's crash logs (1.0): crash\<time>.log and .dmp, for a crash and also for an error that was handled.
        $crashDir = Join-Path $fh 'crash'
        $cr = @(Get-ChildItem -LiteralPath $crashDir -File -Filter '*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending)
        if ($cr.Count -gt 0) {
            Add-CsResult INFO 'Crash logs' ("{0} in {1}; the newest: {2}, written {3}" -f $cr.Count, $crashDir, $cr[0].Name, $cr[0].LastWriteTime.ToString('yyyy-MM-dd HH:mm')) '' 'Fahrenheit writes one (with a .dmp) when the game crashes, and also for an error that the game or a driver went on to handle: one can be there without a crash. They name Windows user folders (your user name): look before you post one publicly, and send a .dmp only privately'
        } else { Add-CsResult INFO 'Crash logs' "none in $crashDir" }
    } else { Add-CsResult INFO 'Fahrenheit logs' 'not checked: no Fahrenheit folder' }

    # -------- FFX-60fps
    Write-CsSection 'FFX-60fps'
    $fpsVal = 0
    $cfgMenu = ''   # CFG-MENU in fps60.ini, for the last run's crash below: off | on | unset ('' not checked)
    if ($game) {
        $fdll = Join-Path $game 'fps60_ffx.dll'; $dbg = Join-Path $game 'dbghelp.dll'; $fini = Join-Path $game 'fps60.ini'
        $haveF = Test-Path -LiteralPath $fdll; $haveD = Test-Path -LiteralPath $dbg
        $loader = $haveD -and (Test-CsFps60Loader $dbg)
        if (-not $haveF) {
            Add-CsResult INFO 'FFX-60fps' 'not installed (optional, recommended: README.md, section 3)'
            if ($loader) { Add-CsResult INFO 'dbghelp.dll' "FFX-60fps's loader, without fps60_ffx.dll (the game runs at 30 fps)" }
            elseif ($haveD) { Add-CsResult INFO 'dbghelp.dll' 'another mod uses dbghelp.dll in the game folder (FFX-60fps would need that name too)' }
        } else {
            $fv = ''; $fdate = ''; $fsize = ''
            try { $fi = Get-Item -LiteralPath $fdll; $fv = "$($fi.VersionInfo.ProductVersion)".Trim(); $fdate = $fi.LastWriteTime.ToString('yyyy-MM-dd'); $fsize = '{0:N0} KB' -f ($fi.Length / 1KB) } catch { }
            $parts = @("fps60_ffx.dll$(if ($fv) { " $fv" })")   # (a comma binds before +: each part on its own)
            if ($fdate) { $parts += $fdate }
            if ($fsize) { $parts += $fsize }
            $desc = $parts -join ', '
            Add-CsResult INFO 'FFX-60fps' "found ($desc)" '' $CsFps60Note
            if (-not $haveD) { Add-CsResult WARN 'dbghelp.dll' 'missing: FFX-60fps is loaded through it, so it does not run' 'copy dbghelp.dll from the FFX-60fps release next to FFX.exe (or remove fps60_ffx.dll)' }
            elseif ($loader) { Add-CsResult PASS 'dbghelp.dll' "FFX-60fps's loader" }
            else { Add-CsResult WARN 'dbghelp.dll' "not FFX-60fps's loader (another mod's?)" "FFX-60fps says never to install it next to another mod that uses dbghelp.dll: keep one of them" }
            if (Test-Path -LiteralPath $fini) {
                $fi = Read-CsIni $fini
                $raw = if ($fi -and $fi.ContainsKey('fps')) { $fi['fps'] } else { '' }
                if (-not [int]::TryParse(($raw -replace '\s*[;#].*$', ''), [ref]$fpsVal)) { $fpsVal = 0 }
                $suit = switch ($fpsVal) { 90 { 'Virtual Desktop at 90 Hz (recommended)' } 60 { 'Virtual Desktop at 120 Hz (or 60)' } 120 { 'Virtual Desktop at 120 Hz' } 72 { 'Virtual Desktop at 72 Hz' } default { 'a headset rate that is a multiple of it' } }
                if ($fpsVal -gt 0) { Add-CsResult INFO 'fps60.ini' "fps=${fpsVal}: suits $suit" }
                else { Add-CsResult WARN 'fps60.ini' 'no fps= value' 'set fps=90 in fps60.ini (or: .\tools\game-settings.ps1 -Profile vr -Fps 90)' }
            } else { Add-CsResult WARN 'fps60.ini' 'missing next to FFX.exe (FFX-60fps runs with its defaults)' 'copy fps60.ini from the FFX-60fps release and set fps=90' }
            # CFG-MENU (FFX-60fps's own rows in the game's Config page; on unless [rows] says CFG-MENU=0): with it on, those
            # rows start too early under Fahrenheit and the game closes at startup. Read as FFX-60fps reads it (paths.ps1).
            $cfgFix = 'set CFG-MENU=0 under [rows] in fps60.ini in the game folder, or run Install.cmd, which offers to do it'
            $cfgNote = "FFX-60fps's own rows then leave the game's Config page; its settings stay in fps60.ini (README.md, section 3)"
            $cfgWhy = "with it on, FFX-60fps's Config-page rows start too early under Fahrenheit and the game closes at startup"
            if (-not (Test-Path -LiteralPath $fini)) { $cfgMenu = 'unset'; Add-CsResult WARN 'CFG-MENU' "on (no fps60.ini, and on is FFX-60fps's default): $cfgWhy" $cfgFix $cfgNote }
            else {
                $cmi = Read-FfxvrFps60Ini $fini
                if ($null -eq $cmi.Text) { Add-CsResult WARN 'CFG-MENU' "fps60.ini could not be read ($($cmi.Error))" 'close the game, then check again' }
                else {
                    $cmr = Get-FfxvrFps60CfgMenu $cmi.Text
                    $cfgMenu = $cmr.State
                    if ($cmi.Utf16) { $cfgFix = 'set CFG-MENU=0 under [rows] in fps60.ini in the game folder (in Notepad: the file is UTF-16, which Install.cmd does not edit)' }
                    if ($cmr.State -eq 'off') { Add-CsResult PASS 'CFG-MENU' "off (CFG-MENU=$($cmr.Value) under [rows] in fps60.ini)" }
                    elseif ($cmr.State -eq 'on') { Add-CsResult WARN 'CFG-MENU' "on (CFG-MENU=$($cmr.Value) in the first [rows] section of fps60.ini): $cfgWhy" $cfgFix $cfgNote }
                    elseif ($cmr.Found) { Add-CsResult WARN 'CFG-MENU' "on (CFG-MENU=$($cmr.Value) in fps60.ini is not a number, so FFX-60fps uses its default, on): $cfgWhy" $cfgFix $cfgNote }
                    elseif ($cmr.Rows) { Add-CsResult WARN 'CFG-MENU' "on (fps60.ini has no CFG-MENU line in its first [rows] section, which is the one FFX-60fps reads; on is its default): $cfgWhy" $cfgFix $cfgNote }
                    else { Add-CsResult WARN 'CFG-MENU' "on (fps60.ini has no [rows] section that FFX-60fps reads, and on is its default): $cfgWhy" $cfgFix $cfgNote }
                }
            }
            # PERF-002 (0.3.0-alpha.1; on unless [rows] says PERF-002=0, and FFX-60fps's own fps60.ini says PERF-002=1): it steps
            # the rate down when it thinks the PC cannot hold it. In VR it takes the headset's pacing for a slow PC and holds a
            # lower rate (60 at fps=90) through battles. Read as FFX-60fps reads it (paths.ps1), like CFG-MENU; never written.
            $p2Fix = 'set PERF-002=0 under [rows] in fps60.ini in the game folder, or run Install.cmd, which offers to do it'
            $p2Note = "FFX-60fps then keeps the fps= rate of fps60.ini; if the PC cannot hold it, set a lower fps= there (README.md, section 3)"
            $p2Why = "in VR it takes the headset's frame pacing for a slow PC and steps the frame rate down (90 to 60), mostly in battles"
            if (-not (Test-Path -LiteralPath $fini)) { Add-CsResult WARN 'PERF-002' "on (no fps60.ini, and on is FFX-60fps's default): $p2Why" $p2Fix $p2Note }
            else {
                $p2i = Read-FfxvrFps60Ini $fini
                if ($null -eq $p2i.Text) { Add-CsResult WARN 'PERF-002' "fps60.ini could not be read ($($p2i.Error))" 'close the game, then check again' }
                else {
                    $p2r = Get-FfxvrFps60Perf002 $p2i.Text
                    if ($p2i.Utf16) { $p2Fix = 'set PERF-002=0 under [rows] in fps60.ini in the game folder (in Notepad: the file is UTF-16, which Install.cmd does not edit)' }
                    if ($p2r.State -eq 'off') { Add-CsResult PASS 'PERF-002' "off (PERF-002=$($p2r.Value) under [rows] in fps60.ini)" }
                    elseif ($p2r.State -eq 'on') { Add-CsResult WARN 'PERF-002' "on (PERF-002=$($p2r.Value) in the first [rows] section of fps60.ini): $p2Why" $p2Fix $p2Note }
                    elseif ($p2r.Found) { Add-CsResult WARN 'PERF-002' "on (PERF-002=$($p2r.Value) in fps60.ini is not a number, so FFX-60fps uses its default, on): $p2Why" $p2Fix $p2Note }
                    elseif ($p2r.Rows) { Add-CsResult WARN 'PERF-002' "on (fps60.ini has no PERF-002 line in its first [rows] section, which is the one FFX-60fps reads; on is its default): $p2Why" $p2Fix $p2Note }
                    else { Add-CsResult WARN 'PERF-002' "on (fps60.ini has no [rows] section that FFX-60fps reads, and on is its default): $p2Why" $p2Fix $p2Note }
                }
            }
        }
    } else { Add-CsResult INFO 'FFX-60fps' 'not checked: no game folder' }

    # -------- GameSetting.ini
    Write-CsSection 'Game settings'
    $docs = Get-CsDocuments
    $gsi = $null; if ($docs) { try { $gsi = [IO.Path]::Combine($docs, 'SQUARE ENIX', 'FINAL FANTASY X&X-2 HD Remaster', 'GameSetting.ini') } catch { } }
    if (-not $gsi -or -not (Test-Path -LiteralPath $gsi)) {
        Add-CsResult WARN 'GameSetting.ini' 'not found in Documents\SQUARE ENIX\FINAL FANTASY X&X-2 HD Remaster' 'start the game once normally from Steam (it writes the file), then close it'
    } else {
        $g = Read-CsIni $gsi
        if ($null -eq $g) { Add-CsResult WARN 'GameSetting.ini' 'not readable' 'close the game and its launcher, then check again' }
        else {
            $vs = if ($g.ContainsKey('vsync')) { $g['vsync'] } else { '' }
            # The game writes VSync=Off / On; Off, 0 and False all count as off.
            $vsOff = @('0', 'off', 'false') -contains ([string]$vs).Trim().ToLowerInvariant()
            if ($fpsVal -gt 60 -and -not $vsOff) { Add-CsResult WARN 'V-Sync' "VSync=$vs with FFX-60fps at fps=$fpsVal" "set the game's V-Sync off (its Config page, or VSync=Off in GameSetting.ini; the headset paces the frames)" }
            elseif ($vsOff) { Add-CsResult PASS 'V-Sync' "off (VSync=$vs)" }
            else { Add-CsResult INFO 'V-Sync' "VSync=$vs (turn it off when FFX-60fps runs above 60)" }
            $res = if ($g.ContainsKey('resolution')) { $g['resolution'] } else { '' }
            $sm = if ($g.ContainsKey('screenmode')) { $g['screenmode'] } else { '' }
            $disp = Get-CsDisplay
            $m = [regex]::Match($res, '^\s*(\d+)\s*[*xX]\s*(\d+)')
            if (-not $m.Success) { Add-CsResult INFO 'Resolution' "Resolution=$res" }
            else {
                $size = "$($m.Groups[1].Value)x$($m.Groups[2].Value)"
                if ($null -eq $disp) { Add-CsResult INFO 'Resolution' "$size, $sm (the display's modes could not be read here)" }
                else {
                    $listed = @($disp.Modes) -contains $size
                    $note = if ($listed) { 'a size the display lists' } else { "not a size the display lists (FFX VR's res-fix makes that safe; started without the mod the game would crash at the title)" }
                    Add-CsResult INFO 'Resolution' ("$size, $sm; desktop $($disp.Width)x$($disp.Height); $note")
                }
            }
        }
    }

    # -------- Virtual Desktop
    Write-CsSection 'Virtual Desktop'
    if ($procs -contains 'VirtualDesktop.Streamer') { Add-CsResult INFO 'Streamer' 'running' }
    else { Add-CsResult INFO 'Streamer' 'not running now (start it before the game for the headset)' }

    # -------- other tools that hook the game's Direct3D calls, as Fahrenheit does (its docs\guides\guide-compat.md names
    # both). INFO only, and only when they run now.
    Write-CsSection 'Other tools'
    $other = 0
    if (@($procs | Where-Object { $_ -eq 'RTSS' }).Count -gt 0) {
        $other++
        Add-CsResult INFO 'RivaTuner (RTSS)' 'running (RivaTuner Statistics Server; MSI Afterburner''s overlay is this too). It hooks the same Direct3D calls as Fahrenheit' '' 'Fahrenheit needs one setting in it: Setup > General > Compatibility properties > "Use Microsoft Detours API hooking" turned on. Without it Fahrenheit''s own screens (F7, its save and load screen) and the F8 window do not show. If you have problems even so, close it and try again'
    }
    # Special K: its own program running (SKIF), or its DLL under its own name next to FFX.exe. A Special K DLL placed in
    # the game folder under another name (dxgi.dll, d3d11.dll: a "local" install) is not told apart from other tools'
    # DLLs of that name here, and the line says so.
    $sk = @()
    if (@($procs | Where-Object { $_ -like 'SKIF*' }).Count -gt 0) { $sk += 'running (SKIF)' }
    if ($game -and (Test-Path -LiteralPath (Join-Path $game 'SpecialK32.dll'))) { $sk += 'SpecialK32.dll is in the game folder' }
    if ($sk.Count -gt 0) {
        $other++
        Add-CsResult INFO 'Special K' (($sk -join '; ') + '. It hooks the same Direct3D calls as Fahrenheit') '' 'Fahrenheit asks for Special K''s crash handler to be off for the game (UseCrashHandler, in SKIF or the game''s Special K settings). Even then Special K can make Fahrenheit write crash logs and dumps for errors that are not crashes: say that you use it in a bug report. Use mainline Special K, not the old UnX for this game (no longer supported). If you have problems, close it (or take it out of the game folder) and try again'
    }
    if ($other -eq 0) { Add-CsResult INFO 'Other tools' 'RivaTuner (RTSS) and Special K: not found running (a Special K DLL in the game folder under another name, such as dxgi.dll or d3d11.dll, is not detected by this check)' }
    elseif ($sk.Count -eq 0) { Add-CsResult INFO 'Special K' 'not found running (a Special K DLL in the game folder under another name, such as dxgi.dll or d3d11.dll, is not detected by this check)' }

    # -------- game controllers (GitHub #4)
    Write-CsSection 'Game controllers'
    $pads = Get-CsGameControllers
    if ($null -eq $pads) {
        Add-CsResult INFO 'Game controllers' 'could not be listed here (no Get-PnpDevice or CIM): Control Panel > "Set up USB game controllers" (joy.cpl) lists them'
    } elseif (@($pads).Count -eq 0) {
        Add-CsResult INFO 'Game controllers' 'none attached (the VR controllers need none)'
    } else {
        foreach ($p in @($pads)) {
            $ids = if ($p.Vid -and $p.Pid) { "VID_$($p.Vid) PID_$($p.Pid)" } else { 'no VID / PID' }
            if ($p.Kind -eq 'xinput') { Add-CsResult INFO 'Game controller' "$($p.Name) ($ids): XInput, an Xbox-style pad (FFX VR merges the VR controllers into it, and puts it first if another controller is ahead of it)" }
            elseif ($p.Kind -eq 'sim') { Add-CsResult INFO 'Game controller' "$($p.Name) ($ids): a wheel or flight controller: the game ignores these" }
            else {
                Add-CsResult WARN 'Game controller' "$($p.Name) ($ids): not XInput: the game may read it instead of the VR controllers" 'FFX VR now puts the VR controllers first while they are live (vr_pad_first, on by default); if they still do not work, unplug or disable it (Device Manager) for a test' 'a pad without Steam Input, vJoy, a SpaceMouse, a button box or pedals can all count; joy.cpl shows whether it reports input at rest'
            }
        }
    }

    # -------- the last run
    Write-CsSection 'Last run (run-ffx.ps1)'
    $logDir = Join-Path $here 'logs'
    $last = @(Get-ChildItem -LiteralPath $logDir -File -Filter 'run-*.txt' -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^run-\d{8}-\d{6}\.txt$' } |
              Sort-Object LastWriteTime -Descending | Select-Object -First 1)
    if ($last.Count -eq 0) { Add-CsResult INFO 'Run log' "none in $logDir yet" }
    else {
        $t = ''; try { $t = Read-CsLatin1 $last[0].FullName 8388608 -Tail } catch { }   # the end: the exit code and the crash's stack (a texture pack makes the start long)
        $code = ''
        $mm = [regex]::Matches($t, 'Process exited with code (0x[0-9A-Fa-f]+)')
        if ($mm.Count -gt 0) { $code = $mm[$mm.Count - 1].Groups[1].Value.ToUpperInvariant() -replace '^0X', '0x' }
        else {
            $me = [regex]::Matches($t, 'fhstage0 exit code: (-?\d+)')
            if ($me.Count -gt 0) {
                $n = [int64]$me[$me.Count - 1].Groups[1].Value
                if ($n -lt 0) { $n += 4294967296 }
                if ($n -ne 0) { $code = '0x{0:X}' -f $n }
            }
        }
        $name = $last[0].Name
        # This is the LAST RUN's log: the lines say so, with its time. Run by the installer (-FromInstaller) the FFX-60fps
        # crash is a WARN, not a FAIL, like the hook lines above: only a new run can clear it.
        $ran = "the last run ($($last[0].LastWriteTime.ToString('yyyy-MM-dd HH:mm')), $name)"
        $rl = 'FAIL'; if ($FromInstaller) { $rl = 'WARN' }
        if (-not $code) { Add-CsResult PASS 'Run log' "$ran ended without a crash code" }
        elseif ($code -eq '0xC0000005' -and $t -match 'fps60_ffx!' -and $game -and -not (Test-Path -LiteralPath (Join-Path $game 'fps60_ffx.dll'))) {
            Add-CsResult INFO 'Run log' "$ran ended with $code in FFX-60fps, which is not installed now: start the game again"
        } elseif ($code -eq '0xC0000005' -and $t -match 'fps60_ffx!') {
            # FFX-60fps's CFG-MENU row first (the known cause, above); moving FFX-60fps out is the second step.
            $fpsFix = "set CFG-MENU=0 under [rows] in fps60.ini in the game folder (or run Install.cmd, which offers to do it): with CFG-MENU on, FFX-60fps's Config-page rows start too early under Fahrenheit and the game closes at startup. If it still closes, move fps60_ffx.dll (and dbghelp.dll, its loader) out of the game folder and try again (README.md, section 3)"
            if ($cfgMenu -eq 'off') { $fpsFix = "CFG-MENU is off in fps60.ini now: if that run was before it was set, start the game again. If it still closes, move fps60_ffx.dll (and dbghelp.dll, its loader) out of the game folder, try again, and send that run log with a bug report (README.md, section 3)" }
            Add-CsResult $rl 'Run log' "$ran ended with $code (an access violation) in FFX-60fps (fps60_ffx! in the stack)" $fpsFix
            if ($FromInstaller) { Write-CsLine '        note: that is the log of a run before this install, so it is a WARN here and does not count against the install' }
        } elseif ($code -eq '0xC0000409') {
            Add-CsResult WARN 'Run log' "$ran ended with $code (the game's resolution crash, if at the title)" 'install this release (its res-fix patches it); or set a size the display lists: .\tools\game-settings.ps1 -Profile vr (README.md, section 6)'
        } elseif ($code -eq '0xC0000005') {
            Add-CsResult WARN 'Run log' "$ran ended with $code (an access violation)" 'send that run log, its run-*-gamelogs folder and its run-*-fahrenheit-logs-*.zip (Fahrenheit''s session logs folder) with a bug report'
        } else { Add-CsResult WARN 'Run log' "$ran ended with $code" 'send that run log, its run-*-gamelogs folder and its run-*-fahrenheit-logs-*.zip (Fahrenheit''s session logs folder) with a bug report' }
    }
}

if ($DefineOnly) { return }

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if (-not $FromInstaller) {
    Write-CsLine "FFX VR setup check - $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')"
    Write-CsLine 'Read-only: this changes nothing.'
} else { Write-CsLine '[setup check]' }
$v = Get-CsManifestVersion (Join-Path $FfxvrRepo 'mod\ffxvr\ffxvr.manifest.json')
Write-CsLine ("FFX VR $(if ($v) { $v } else { '(source checkout)' }), Windows PowerShell $($PSVersionTable.PSVersion)")
try { Invoke-FfxvrSetupCheck }
catch { Add-CsResult FAIL 'Checker' "stopped early: $($_.Exception.Message)" 'send this output with a bug report' }
$c = $script:CsCount
Write-CsLine ''
Write-CsLine ('Summary: {0} PASS, {1} WARN, {2} FAIL, {3} INFO' -f $c.PASS, $c.WARN, $c.FAIL, $c.INFO)
if ($c.FAIL -gt 0) { Write-CsLine 'Fix the FAIL lines first.' }
elseif ($c.WARN -gt 0) { Write-CsLine 'No FAIL lines. Read the WARN lines if something does not work.' }
else { Write-CsLine 'Everything checked looks right.' }
Write-CsLine 'Send this output with a bug report.'
if (-not $NoSave) {
    $logDir = Join-Path $FfxvrRepo 'logs'
    $out = Join-Path $logDir "setup-check-$stamp.txt"
    try {
        if (-not (Test-Path -LiteralPath $logDir)) { New-Item -ItemType Directory -Force -Path $logDir | Out-Null }
        [IO.File]::WriteAllLines($out, $script:CsLines.ToArray(), $FfxvrUtf8)
        Write-Host "Saved to $out"
    } catch { Write-Host "Could not save $out ($($_.Exception.Message)); copy the text above instead." }
}
exit $c.FAIL
