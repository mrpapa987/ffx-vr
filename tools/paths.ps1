# paths.ps1 - where things are, for every script in tools\. Dot-sourced:
#     . (Join-Path $PSScriptRoot 'paths.ps1')
#
# Definitions only: nothing in this file may do work when it is dot-sourced, apart from loading
# tools\paths.local.ps1. It ships in the player zip and must run in Windows PowerShell 5.1.
#
# $FfxvrRepo   this repository (the folder above tools\), wherever it was cloned
# Get-FfxvrGame  the game's install folder, found in this order:
#   1. the environment variable FFXVR_GAME_DIR
#   2. tools\paths.local.ps1 (your own file, not in git), containing one line such as
#          $FfxvrGameOverride = 'D:\SteamLibrary\steamapps\common\FINAL FANTASY FFX&FFX-2 HD Remaster'
#   3. Steam: its install folder from the registry, plus every library in libraryfolders.vdf
# A folder only counts if FFX.exe is in it. Nothing here points at any one person's PC.
# Get-FfxvrFh    Fahrenheit's folder (the one with bin\fhstage0.exe in it), found in this order:
#   1. the environment variable FFXVR_FH_DIR
#   2. tools\paths.local.ps1, containing a line such as
#          $FfxvrFhOverride = 'D:\Games\Fahrenheit'
#   3. <game>\fahrenheit (the default, and the only place the docs describe)
# An override (1 or 2) that names a folder without bin\fhstage0.exe is an error, never a silent fall back to 3.
#
# Paths are tested with -LiteralPath ('[' and ']' are wildcards to -Path, e.g. 'D:\Games [SSD]'),
# and built with [IO.Path]::Combine where a drive may be missing (Join-Path throws "Cannot find
# drive" for a Steam library on an unplugged disk).

$FfxvrRepo         = Split-Path -Parent $PSScriptRoot
$FfxvrGameName     = 'FINAL FANTASY FFX&FFX-2 HD Remaster'
# Two Fahrenheit versions (0.3.0-alpha.1; docs\setup.md, "Fahrenheit 1.0.0: what the tools expect"):
# - the Fahrenheit.Sdk the mod is BUILT against. ffxvr.csproj's Sdk="Fahrenheit.Sdk/<version>" must equal it (build-mod and
#   package-release check). It stays 1.0.0: a mod built against an older Fahrenheit loads into a later 1.x (the runtime
#   binds the fh assembly that is loaded, of the same or a higher version), but one built against 1.1.0 would not load
#   into 1.0.x;
# - the Fahrenheit release players are pointed at: the recommended one, tested, whose zip and page the tools and docs name.
# Every release the mod was tested on is in $FfxvrFhTested (version, commit); the version policy is Get-FfxvrFhVerdict.
$FfxvrFhSdkVersion = '1.0.0'
$FfxvrFhVersion    = '1.1.0'
$FfxvrFhCommit     = 'c649d2906c51db5f647f0d63c33a7e1bafea777c'   # tag v1.1.0
$FfxvrFhTested     = @(@('1.0.0', '4892fc6cb28402ca23b23b4f81d9cb02cdcc544b'),   # tag v1.0.0
                       @('1.1.0', 'c649d2906c51db5f647f0d63c33a7e1bafea777c'))   # tag v1.1.0 ($FfxvrFhCommit)
# The Fahrenheit versions this FFX VR runs on, as the tools say it to the player.
$FfxvrFhSeries     = '1.0.x or 1.1.x'
# The .NET that this Fahrenheit.Sdk builds for (its Sdk.props TargetFramework: net11.0 in 1.0.0 and in 1.1.0 alike, and
# both runtimes need the .NET 11 runtime). build-mod needs this SDK, and build-mod and
# package-release take the managed output only from a ...\<FfxvrTfm>\ folder, so an old build for another Fahrenheit
# (an older Fahrenheit built for the .NET before) is never deployed or packed. The two must agree (tests\pins.py checks).
$FfxvrDotnetMajor  = 11
$FfxvrTfm          = 'net11.0'
# What Fahrenheit 1.0 and 1.1 need on the PC besides themselves (their docs\guides\guide-install.md, the same in both): the
# .NET runtime above and the Visual C++ Redistributable, each in x86 and in x64. Only the x86 ones are loaded into the game (it is 32-bit); the x64
# ones are for Fahrenheit's own launcher and mod manager (fhstart.exe, fhmodmgr.exe). The lowest Visual C++ version is the
# one Fahrenheit 1.0.0's mod manager asks for (its src\modmgr\src\ui\checks.cs: MSVC 19.52.37029, which is the
# redistributable 14.52.37029). 1.1.0's mod manager asks for 37025 (the same file); ours stays 37029, the stricter of
# the two, so it holds for both. The docs name the same number (tests\pins.py checks).
$FfxvrVcMin        = '14.52.37029'
# Fahrenheit's Windows release zip for $FfxvrFhVersion and its download page (the docs name the same file; pins.py checks).
$FfxvrFhZip        = "fahrenheit_release_windows_v$FfxvrFhVersion.zip"
$FfxvrFhUrl        = "https://github.com/fahrenheit-crew/fahrenheit/releases/tag/v$FfxvrFhVersion"
$FfxvrGameOverride = $null
$FfxvrFhOverride   = $null
$ffxvrLocal = Join-Path $PSScriptRoot 'paths.local.ps1'
if (Test-Path -LiteralPath $ffxvrLocal) { . $ffxvrLocal }

# Every program that runs from the game folder, and so loads its dbghelp.dll (FFX-60fps's proxy)
# or rewrites GameSetting.ini. The default game check needs only FFX and Fahrenheit's stage 0.
$FfxvrRootExes = @('FFX', 'FFX-2', 'FFX&X-2_LAUNCHER', 'FFX&X-2_Will', 'fhstage0')
$FfxvrUtf8     = New-Object Text.UTF8Encoding $false

# The mod's diagnostic settings keys (tools\set-logging.ps1, install-mod.ps1), with the value each logging profile writes
# ($null: that profile leaves the key as it is):
#   Release = a fresh install: every diagnostic off (also what the mod uses for an absent key, except diag_verbose in a
#             settings text older than ini_rev 2, which the mod reads as 1);
#   Verbose = more logging only, for a player's bug report: the periodic lines and the load: lines; no extra hooks, patches
#             or samplers;
#   Dev     = the developer's set, hooks and profilers included (they cost frame time and change how the game runs).
# Keep in step with diag_on() in src\managed\logging.cs (its thirteen keys, plus vr_hands_debug, which the mod does not count as a
# diagnostic in its F8 header but which draws debug shapes and writes log lines).
$FfxvrDiagKeys = [ordered]@{
    diag_verbose       = @{ Release = '0'; Verbose = '1';   Dev = '1' }   # the periodic log lines, the camera trace, Ctrl+F9 dumps
    diag_build7        = @{ Release = '0'; Verbose = $null; Dev = '1' }   # build 7: game-function hooks, cursor / timing lines, the stall watchdog
    diag_load          = @{ Release = '0'; Verbose = $null; Dev = '1' }   # the load lines' expensive parts (address-space walks, stack walks)
    diag_load_lines    = @{ Release = '0'; Verbose = '1';   Dev = '1' }   # one load: line per load (no hook of its own)
    diag_actors        = @{ Release = '0'; Verbose = $null; Dev = $null } # the actors: line every 10 s (Fahrenheit's log)
    diag_sphere        = @{ Release = '0'; Verbose = $null; Dev = $null } # the sphere research log anywhere (sph: lines; in the cloisters it runs with any diagnostic on)
    diag_weapon        = @{ Release = '0'; Verbose = $null; Dev = $null } # the weapon research log in battles (wpn: lines)
    diag_battle        = @{ Release = '0'; Verbose = $null; Dev = $null } # the battle research log (cmd: / vis: / fx: lines; a detour on the game's command parser while it is on)
    diag_cluster_bytes = @{ Release = '0'; Verbose = $null; Dev = '1' }   # the game pool's alloc / free hooks (next launch)
    diag_va_log        = @{ Release = '0'; Verbose = $null; Dev = '1' }   # the ntdll reservation patch (next launch)
    diag_transition    = @{ Release = '0'; Verbose = $null; Dev = '1' }   # the per-frame bt: lines and the first glass break's frame census
    diag_load_prof     = @{ Release = '0'; Verbose = $null; Dev = '2' }   # the load profiler: a sampler thread, probe hooks (next launch)
    diag_crash_lastwords = @{ Release = '0'; Verbose = $null; Dev = '1' } # developers only: our own last-words exception / CRT handlers (next launch); never in a player's install (Fahrenheit's crash logs are the reports)
    vr_hands_debug     = @{ Release = '0'; Verbose = $null; Dev = $null } # VR hands' debug bits (wrist axes, boxes, placement lines in the log); not in diag_on()
}
# VR hands: the hand packs the mod ships, ours (tools\hands\make-generic-hand.py, MIT): assets\hands\<name>\ in the
# repository, mod\ffxvr\hands\<name>\ in the release zip, <game>\fahrenheit\mods\ffxvr\hands\<name>\ installed. The tools
# write and remove only these folders. A user's own pack (often made from a game model) lives in Fahrenheit's state folder
# since 0.2.0-alpha.2 (Get-FfxvrPlayerDir 'hands'), or under the mod folder's hands\ from an older install until the mod moves
# it: it is never copied, packaged or deleted by any tool.
$FfxvrHandPacks = @('generic-glove', 'generic')
# FMV depth: fmvdepth\ (.fvd files, manifest.json, convert.log, preview\), made on the user's PC by
# tools\convert-fmv-depth.ps1 from the game's own videos (1-2 hours of GPU time to remake): in Fahrenheit's state folder since
# 0.2.0-alpha.2 (Get-FfxvrPlayerDir 'fmvdepth'), or <game>\fahrenheit\mods\ffxvr\fmvdepth\ from an older install until the
# mod moves it. It is private and derived from the game: no tool may package, copy or collect it, and no tool deletes it.
$FfxvrFmvDepthDir = 'fmvdepth'
# What the mod writes into its folder besides its DLLs: captures and dumps when Fahrenheit's session logs folder is not found
# (since 0.2.0-alpha.2 they go into that folder, with the logs), bone_labels.txt before 0.2.0-alpha.2; and, before
# 0.2.0-alpha.1 (or when Fahrenheit's session logs folder is not found), its logs. The .prev.log names are from before 0.2.0-alpha.1 (no longer
# written): listed so -DeleteLogs clears old ones, and so is ffxvr.ini.tmp, the old settings' temp file. (The settings
# themselves are no longer in the mod folder since 0.2.0-alpha.1: Get-FfxvrSettingsFile below.)
$FfxvrLogPatterns = @(   # install-mod -DeleteLogs deletes exactly these
                      'ffxvr_diag.log', 'ffxvr_diag.prev.log', 'ffxvr_native.log', 'ffxvr_trace.log', 'ffxvr_stacks.log',
                      'ffxvr_frame.log', 'ffxvr_frame_auto.log', 'ffxvr_frame_auto.prev.log', 'ffxvr_cbdump_*.txt', 'ffxvr_bones_*.bin',
                      'img_*.bmp', 'od_*_img_*.bmp', 'seq_*.bmp', 'ui_atlas_*.dds', 'battle_atlas.dds', 'ffxvr.ini.tmp')

# Fahrenheit 1.0's per-session logs (its docs\design\install-structure.md, "logs"; its src\core\paths.cs and module.cs):
# <fahrenheit>\logs\<yyyyMMdd_HHmmss>\, one folder per game session, named after the time (UTC) at which the framework
# started, holding one log per module, named after the module's full type name (ours: $FfxvrModuleLog), and the framework's
# own (core.log). A bug report is that folder, zipped. Since 0.2.0-alpha.1 FFX VR writes its own logs there too
# ($FfxvrDiagLog, ffxvr_native.log, ...: src\managed\log_dir.cs). Fahrenheit's mod manager and launcher make session folders
# as well, without our module's log: Get-FfxvrLogSession skips those. run-ffx.ps1 and check-setup.ps1 use these.
$FfxvrModuleLog = 'FFXVR.FFXVRModule.log'
$FfxvrDiagLog   = 'ffxvr_diag.log'

# A session folder's name as its time (UTC), or $null when the name is not one ('yyyyMMdd_HHmmss', exactly). The cases
# tools\selftest-paths.ps1 runs, and tests\pins.py through its Python copy (keep the three in step):
#   '20261220_134501'    2026-12-20 13:45:01        '20261220_1345'      none
#   '20270101_000000'    2027-01-01 00:00:00        '20261340_000000'    none
#   'notes'              none                       ' 20261220_134501'   none
#   '20261220_134501_2'  none                       '2026122_1345011'    none
function Get-FfxvrLogSessionTime([string]$Name) {
    if ("$Name" -notmatch '^\d{8}_\d{6}$') { return $null }
    $t = [datetime]::MinValue
    $st = [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal
    if (-not [datetime]::TryParseExact($Name, 'yyyyMMdd_HHmmss', [Globalization.CultureInfo]::InvariantCulture, $st, [ref]$t)) { return $null }
    return $t
}

# The session folders under <fahrenheit>\logs ($Fh: Fahrenheit's folder), newest first: each an object with Dir (its full
# path), Name, TimeUtc and Ours ($FfxvrModuleLog is in it: FFX VR ran in that session). An empty array when there are none.
function Get-FfxvrLogSessions([string]$Fh) {
    $out = @()
    if (-not $Fh) { return ,$out }
    $root = $null
    try { $root = [IO.Path]::Combine($Fh, 'logs') } catch { return ,$out }
    foreach ($d in @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending)) {
        $t = Get-FfxvrLogSessionTime $d.Name
        if ($null -eq $t) { continue }
        $out += [pscustomobject]@{ Dir = $d.FullName; Name = $d.Name; TimeUtc = $t; Ours = (Test-Path -LiteralPath (Join-Path $d.FullName $FfxvrModuleLog)) }
    }
    return ,$out
}

# The newest session folder in which FFX VR ran (Get-FfxvrLogSessions' Ours), or with -SinceUtc only one that started at or
# after that time (a run's start: the folder's name is cut to the second, so the caller allows a second or two). A folder
# named more than a minute after now is skipped: a session from a time the PC's clock was ahead would otherwise stay the
# "newest" for good (src\managed\log_dir.cs skips it the same way). $null when there is none.
function Get-FfxvrLogSession([string]$Fh, [datetime]$SinceUtc = [datetime]::MinValue) {
    $all = Get-FfxvrLogSessions $Fh   # (assigned, not @(...): the function returns its array as one object)
    $hi = [datetime]::UtcNow.AddMinutes(1)
    foreach ($s in $all) {
        if ($s.Ours -and $s.TimeUtc -ge $SinceUtc -and $s.TimeUtc -le $hi) { return $s }
    }
    return $null
}

# FFX VR's settings (0.2.0-alpha.1). Fahrenheit 1.0 gives each module one global state file (its docs\design\state.md; its
# src\core\paths.cs and mods.cs): <fahrenheit>\state\global\<mod id>\<module's full type name>, no extension; ours is
# <fahrenheit>\state\global\ffxvr\FFXVR.FFXVRModule. Fahrenheit opens it before the module's init (made empty the first
# time), read and write, sharing read and write but not delete, and never closes it: while the game runs a tool can read
# it (opened with read-write sharing, as Read-FfxvrSettingsText does) but must not write it (the mod rewrites it). FFX VR
# keeps the text that was ffxvr.ini in it, under a [settings] header (src\managed\settings_state.cs); at its first start
# after the update it moves an old mods\ffxvr\ffxvr.ini in, once, and renames that file to ffxvr.ini.migrated.
$FfxvrModuleType = 'FFXVR.FFXVRModule'

# The settings part of a settings text, by the mod's rule (settings_state.cs gs_split): every line before the first section
# header ('[name]' alone on a line, spaces around it allowed) that is not [settings] (any letter case), without the
# [settings] lines themselves. An old ffxvr.ini has no header: all of it is the settings part. Returns an object: Text (the
# settings part), Keys (its key lines: not blank, not starting with '#', with an '='; the mod counts the same), End (the
# index, in $Text -split "`n", of the first line after the settings part: the line count when there is none) and Rest
# (a later section is there). The cases tools\selftest-paths.ps1 runs, and tests\pins.py through its Python copy (keep the
# three in step); | separates lines:
#   ''                                  keys 0   rest no
#   'a=1|b=2'                           keys 2   rest no
#   '[settings]|a=1|# c=3'              keys 1   rest no
#   '[settings]|a=1|[grips]|g=1'        keys 1   rest yes
#   '[SETTINGS]|a=1|[settings]|b=2'     keys 2   rest no
#   'a=1|[other]|b=2|[settings]|c=3'    keys 1   rest yes
#   ' [grips] |a=1'                     keys 0   rest yes
function Get-FfxvrSettingsPart([string]$Text) {
    $lines = "$Text" -split "`n", 0
    $keep = New-Object System.Collections.Generic.List[string]
    $keys = 0; $end = $lines.Count
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $t = $lines[$i].Trim()
        $hdr = ($t.Length -ge 2 -and $t[0] -eq '[' -and $t[$t.Length - 1] -eq ']')
        if ($hdr -and -not [string]::Equals($t, '[settings]', [StringComparison]::OrdinalIgnoreCase)) { $end = $i; break }
        if ($hdr) { continue }
        $keep.Add($lines[$i])
        if ($t.Length -gt 0 -and $t[0] -ne '#' -and $t.IndexOf('=') -ge 0) { $keys++ }
    }
    return [pscustomobject]@{ Text = ($keep.ToArray() -join "`n"); Keys = $keys; End = $end; Rest = ($end -lt $lines.Count) }
}

# Does a settings text look damaged, by the mod's rule (settings_state.cs gs_damaged)? A NUL anywhere, or text in which no
# line is a setting (an '=' after its first character), a comment ('#' or ';') or a section header. Blank is not damaged.
# The mod copies a damaged file to <file>.bad (never over an existing one) and starts from the defaults. The cases (the same
# three places; | separates lines, \0 stands for a NUL):
#   ''                    fine       'garbage|more'        damaged
#   '[settings]'          fine       'a=1|\0'              damaged
#   'a=1'                 fine       'x|=1'                damaged
#   '# only a comment'    fine
function Test-FfxvrSettingsDamaged([string]$Text) {
    if ("$Text".IndexOf([char]0) -ge 0) { return $true }
    $any = $false
    foreach ($raw in ("$Text" -split "`n")) {
        $t = $raw.Trim()
        if ($t.Length -eq 0) { continue }
        if ($t[0] -eq '#' -or $t[0] -eq ';' -or $t.IndexOf('=') -gt 0 -or ($t[0] -eq '[' -and $t[$t.Length - 1] -eq ']')) { return $false }
        $any = $true
    }
    return $any
}

# Which file holds the settings that the mod will use at its next start, by its rule (settings_state.cs gs_open), from the
# key counts of the global state file's settings part ($StateKeys, 0 when it is absent), whether it looks damaged, and the
# old ffxvr.ini's key count ($IniKeys, 0 when it is absent or has a NUL in it):
#   'state'    the global state file has settings (an old ffxvr.ini next to the mod is ignored)
#   'ini'      it has none (or is damaged: the mod sets it aside) and the old ffxvr.ini has some: moved in at the next start
#   'damaged'  it is damaged and there is no old ffxvr.ini to take its place: the defaults at the next start
#   'none'     neither has settings: the defaults; the mod writes the global state file at the first change
# The cases (the same three places): state keys, damaged, ini keys -> kind
#   0 no 0 none      5 no 0 state     5 no 7 state     0 no 7 ini
#   0 yes 7 ini      0 yes 0 damaged  3 yes 0 damaged  3 yes 7 ini
function Get-FfxvrSettingsKind([int]$StateKeys, [bool]$StateDamaged, [int]$IniKeys) {
    if ($StateDamaged) { if ($IniKeys -gt 0) { return 'ini' } else { return 'damaged' } }
    if ($StateKeys -gt 0) { return 'state' }
    if ($IniKeys -gt 0) { return 'ini' }
    return 'none'
}

# A settings file's text, read as the mod reads it (UTF-8, or what a byte order mark says), shared for reading and writing:
# it works while the game runs and holds the global state file open. Throws when the file cannot be read.
function Read-FfxvrSettingsText([string]$Path) {
    $fs = New-Object IO.FileStream($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    try {
        $sr = New-Object IO.StreamReader($fs, $FfxvrUtf8, $true)
        try { return $sr.ReadToEnd() } finally { $sr.Dispose() }
    } finally { $fs.Dispose() }
}

# Where FFX VR's settings are for Fahrenheit's folder $Fh: the one helper every tool uses to read or change them. Never
# writes. Returns an object:
#   Path       the file the tools read and change: the global state file, or the old ffxvr.ini while it is not moved yet
#              (Kind 'ini'); for Kind 'none' and 'damaged' the global state file (a new one goes there)
#   Kind       Get-FfxvrSettingsKind: 'state', 'ini', 'damaged' or 'none'
#   Where      the file in words, from Fahrenheit's folder ('state\global\ffxvr\FFXVR.FFXVRModule')
#   StatePath, IniPath   the two files; StateExists, IniExists; StateKeys, IniKeys; StateDamaged
#   Text       the text of Path (Kind 'state' or 'ini'), else ''
#   Migrated   the names of the old ffxvr.ini.migrated* files in the mod folder (the mod's one-time move left them)
#   Error      '' or why a file could not be read (then Kind is not to be trusted)
function Get-FfxvrSettingsFile([string]$Fh) {
    $state = $null; $ini = $null
    if ($Fh) { try { $state = [IO.Path]::Combine($Fh, 'state', 'global', 'ffxvr', $FfxvrModuleType); $ini = [IO.Path]::Combine($Fh, 'mods', 'ffxvr', 'ffxvr.ini') } catch { $state = $null } }
    $o = [pscustomobject]@{ Path = $state; Kind = 'none'; Where = "state\global\ffxvr\$FfxvrModuleType"; StatePath = $state; IniPath = $ini
                            StateExists = $false; IniExists = $false; StateKeys = 0; IniKeys = 0; StateDamaged = $false; Text = ''; Migrated = @(); Error = '' }
    if (-not $state) { $o.Error = 'Fahrenheit''s folder is not known'; return $o }
    $stText = ''; $iniText = ''
    if (Test-Path -LiteralPath $state -PathType Leaf) {
        $o.StateExists = $true
        try { $stText = Read-FfxvrSettingsText $state } catch { $o.Error = "could not read $state ($($_.Exception.Message))"; return $o }
        $o.StateDamaged = Test-FfxvrSettingsDamaged $stText
        $o.StateKeys = (Get-FfxvrSettingsPart $stText).Keys
    }
    if (Test-Path -LiteralPath $ini -PathType Leaf) {
        $o.IniExists = $true
        try { $iniText = Read-FfxvrSettingsText $ini } catch { $o.Error = "could not read $ini ($($_.Exception.Message))"; return $o }
        if ($iniText.IndexOf([char]0) -lt 0) { $o.IniKeys = (Get-FfxvrSettingsPart $iniText).Keys }
    }
    $o.Migrated = @(Get-ChildItem -LiteralPath (Split-Path -Parent $ini) -File -Filter 'ffxvr.ini.migrated*' -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
    $o.Kind = Get-FfxvrSettingsKind $o.StateKeys $o.StateDamaged $o.IniKeys
    if ($o.Kind -eq 'ini') { $o.Path = $ini; $o.Where = 'mods\ffxvr\ffxvr.ini'; $o.Text = $iniText }
    elseif ($o.Kind -eq 'state') { $o.Text = $stText }
    return $o
}

# The player's own data (0.2.0-alpha.2): Fahrenheit's state folder for the mod, <fahrenheit>\state\global\ffxvr\, the folder
# that holds the settings file (Get-FfxvrSettingsFile). Fahrenheit 1.0.0 makes it for the mod (its src\core\paths.cs
# get_for_module) and nothing of Fahrenheit's, its mod manager's or its launcher's deletes or lists anything under state\.
# In it:
#   hands\<pack>\   the player's own hand packs (tools\import-hands.ps1); the two shipped packs stay in the mod folder
#   fmvdepth\       the FMV depth (tools\convert-fmv-depth.ps1)
# The mod looks there first, then in the mod folder (an older install), and at its start renames the player's own packs and
# fmvdepth\ from the mod folder into the state folder (src\managed\player_data.cs; Move-FfxvrPlayerData does the same for a
# tool). No tool deletes anything there; to keep it, copy the state\global\ffxvr\ folder.
# Get-FfxvrPlayerDir: the folder for $Kind ('state': the state folder itself, 'hands', 'fmvdepth', any letter case) under
# Fahrenheit's folder $Fh, as a string; $null when $Fh is empty or $Kind is none of those, so no caller builds a path from
# nothing. It never touches the disk. The cases tools\selftest-paths.ps1 runs, and tests\pins.py through its Python copy
# (keep the three in step):
#   'C:\G\fahrenheit'    state      C:\G\fahrenheit\state\global\ffxvr
#   'C:\G\fahrenheit'    hands      C:\G\fahrenheit\state\global\ffxvr\hands
#   'C:\G\fahrenheit\'   fmvdepth   C:\G\fahrenheit\state\global\ffxvr\fmvdepth
#   'D:\Fh'              HANDS      D:\Fh\state\global\ffxvr\hands
#   ''                   hands      none
#   'C:\G\fahrenheit'    art        none
#   'C:\G\fahrenheit'    ''         none
function Get-FfxvrPlayerDir([string]$Fh, [string]$Kind) {
    if (-not $Fh) { return $null }
    $k = "$Kind".ToLowerInvariant()
    if (@('state', 'hands', 'fmvdepth') -notcontains $k) { return $null }
    $state = [IO.Path]::Combine($Fh, 'state', 'global', 'ffxvr')
    if ($k -eq 'state') { return $state }
    return [IO.Path]::Combine($state, $k)
}

# A folder of the mod folder's hands\ that is a player's own pack, by the mod's rule (src\managed\player_data.cs): not one of
# the shipped packs, not hidden (a leading '.'), and with a hand.json or a .glb in it.
function Test-FfxvrOwnPack([IO.DirectoryInfo]$Dir) {
    if ($null -eq $Dir -or $Dir.Name.StartsWith('.') -or $FfxvrHandPacks -contains $Dir.Name.ToLowerInvariant()) { return $false }
    if (Test-Path -LiteralPath (Join-Path $Dir.FullName 'hand.json') -PathType Leaf) { return $true }
    return (@(Get-ChildItem -LiteralPath $Dir.FullName -File -Filter '*.glb' -ErrorAction SilentlyContinue).Count -gt 0)
}

# What the mod does at its start (player_data.cs data_migrate), for a tool about to write into the state folder before the
# mod has run once: the player's own hand pack folders and fmvdepth\ renamed from <fh>\mods\ffxvr\ into the state folder, one
# rename each ([IO.Directory]::Move: the same drive; to another drive it throws and nothing is moved). Nothing is copied or
# deleted: a folder whose name is taken in the state folder, or that cannot be renamed, stays where it is (the mod reads it
# there). Only with the game closed (the caller checks). Returns the lines to print; none when there was nothing to move.
function Move-FfxvrPlayerData([string]$Fh) {
    $lines = @()
    $state = Get-FfxvrPlayerDir $Fh 'state'
    if (-not $state) { return ,$lines }
    $mod = [IO.Path]::Combine($Fh, 'mods', 'ffxvr')
    if (-not (Test-Path -LiteralPath $mod -PathType Container)) { return ,$lines }
    $todo = @()
    $fd = [IO.Path]::Combine($mod, $FfxvrFmvDepthDir)
    if (Test-Path -LiteralPath $fd -PathType Container) { $todo += ,@($fd, (Get-FfxvrPlayerDir $Fh 'fmvdepth'), "$FfxvrFmvDepthDir\") }
    foreach ($d in @(Get-ChildItem -LiteralPath ([IO.Path]::Combine($mod, 'hands')) -Directory -Force -ErrorAction SilentlyContinue | Sort-Object Name)) {
        if (Test-FfxvrOwnPack $d) { $todo += ,@($d.FullName, [IO.Path]::Combine((Get-FfxvrPlayerDir $Fh 'hands'), $d.Name), "hands\$($d.Name)\") }
    }
    $moved = @(); $left = @()
    foreach ($t in $todo) {
        if (Test-Path -LiteralPath $t[1]) { $left += "$($t[2]) (the state folder already has one)"; continue }
        try {
            [void][IO.Directory]::CreateDirectory((Split-Path -Parent $t[1]))
            [IO.Directory]::Move($t[0], $t[1])
            $moved += $t[2]
        } catch { $left += "$($t[2]) (not moved: $($_.Exception.Message))" }
    }
    if ($moved.Count -gt 0) { $lines += "Moved your own data from the mod folder into Fahrenheit's state folder ($state): $($moved -join ', ') (renamed: nothing copied or deleted)." }
    if ($left.Count -gt 0) { $lines += "Left in the mod folder (the mod still reads it there): $($left -join ', ')." }
    return ,$lines
}

# The player's own data and where it is (read-only), for check-setup and install-mod: an object with
#   StateDir        the state folder (Get-FfxvrPlayerDir 'state'), $null when $Fh is empty
#   Packs           the own hand packs: objects with Name and Where ('state' or 'mod'), by name; a name in both places is
#                   listed once, as 'state' (the copy the mod uses)
#   Both            the names in both places
#   FvdState, FvdMod   the .fvd files in the state folder's and in the mod folder's fmvdepth\
#   ManifestState, ManifestMod   manifest.json there
function Get-FfxvrPlayerData([string]$Fh) {
    $o = [pscustomobject]@{ StateDir = (Get-FfxvrPlayerDir $Fh 'state'); Packs = @(); Both = @(); FvdState = @(); FvdMod = @(); ManifestState = $false; ManifestMod = $false }
    if (-not $o.StateDir) { return $o }
    $mod = [IO.Path]::Combine($Fh, 'mods', 'ffxvr')
    $sp = @(Get-ChildItem -LiteralPath (Get-FfxvrPlayerDir $Fh 'hands') -Directory -Force -ErrorAction SilentlyContinue |
            Where-Object { -not $_.Name.StartsWith('.') -and ((Test-Path -LiteralPath (Join-Path $_.FullName 'hand.json') -PathType Leaf) -or @(Get-ChildItem -LiteralPath $_.FullName -File -Filter '*.glb' -ErrorAction SilentlyContinue).Count -gt 0) } |
            ForEach-Object { $_.Name })
    $mp = @(Get-ChildItem -LiteralPath ([IO.Path]::Combine($mod, 'hands')) -Directory -Force -ErrorAction SilentlyContinue | Where-Object { Test-FfxvrOwnPack $_ } | ForEach-Object { $_.Name })
    $packs = @()
    foreach ($n in $sp) { $packs += [pscustomobject]@{ Name = $n; Where = 'state' } }
    foreach ($n in $mp) {
        if ($sp -contains $n) { $o.Both += $n } else { $packs += [pscustomobject]@{ Name = $n; Where = 'mod' } }
    }
    $o.Packs = @($packs | Sort-Object Name)
    $fs = Get-FfxvrPlayerDir $Fh 'fmvdepth'; $fm = [IO.Path]::Combine($mod, $FfxvrFmvDepthDir)
    $o.FvdState = @(Get-ChildItem -LiteralPath $fs -File -Filter '*.fvd' -ErrorAction SilentlyContinue)
    $o.FvdMod = @(Get-ChildItem -LiteralPath $fm -File -Filter '*.fvd' -ErrorAction SilentlyContinue)
    $o.ManifestState = Test-Path -LiteralPath ([IO.Path]::Combine($fs, 'manifest.json')) -PathType Leaf
    $o.ManifestMod = Test-Path -LiteralPath ([IO.Path]::Combine($fm, 'manifest.json')) -PathType Leaf
    return $o
}

# The diagnostics a settings text has on, as the mod reads them: @('diag_load=1', ...). Only its settings part counts
# (Get-FfxvrSettingsPart). A key listed twice counts as its last value; an absent key is off, except diag_verbose in a text
# older than ini_rev 2 (the mod reads it as 1).
function Get-FfxvrDiagOn([string]$Text) {
    $kv = @{}
    foreach ($raw in ((Get-FfxvrSettingsPart $Text).Text -split "`n")) {
        $line = $raw.Trim(); $eq = $line.IndexOf('=')
        if ($line.Length -eq 0 -or $line[0] -eq '#' -or $eq -lt 0) { continue }
        $kv[$line.Substring(0, $eq).Trim()] = $line.Substring($eq + 1).Trim()
    }
    $rev = 0; if ($kv.ContainsKey('ini_rev')) { [void][int]::TryParse($kv['ini_rev'], [ref]$rev) }
    $on = @()
    foreach ($k in $FfxvrDiagKeys.Keys) {
        if ($kv.ContainsKey($k)) {
            if (@('0', 'false', 'no', 'off') -notcontains $kv[$k].ToLowerInvariant()) { $on += "$k=$($kv[$k])" }
        } elseif ($k -eq 'diag_verbose' -and $rev -lt 2) { $on += 'diag_verbose (absent in settings older than rev 2: read as 1)' }
    }
    return ,$on
}

function Test-FfxvrGame([string]$dir) {
    if (-not $dir) { return $false }
    try { return (Test-Path -LiteralPath ([IO.Path]::Combine($dir, 'FFX.exe'))) } catch { return $false }
}

function Find-FfxvrGame {
    if (Test-FfxvrGame $env:FFXVR_GAME_DIR) { return $env:FFXVR_GAME_DIR }
    if (Test-FfxvrGame $FfxvrGameOverride)  { return $FfxvrGameOverride }
    $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -Name SteamPath -ErrorAction SilentlyContinue).SteamPath
    if (-not $steam) { return $null }
    $steam = $steam -replace '/', '\'
    $libs = @($steam)
    $vdf = $null
    try { $vdf = [IO.Path]::Combine($steam, 'steamapps', 'libraryfolders.vdf') } catch { }
    if ($vdf -and (Test-Path -LiteralPath $vdf)) {
        # The file is UTF-8 (5.1's Select-String reads it as ANSI); backslashes are escaped as \\
        try {
            foreach ($g in [regex]::Matches([IO.File]::ReadAllText($vdf, [Text.Encoding]::UTF8), '"path"\s+"(.+?)"')) {
                $libs += ($g.Groups[1].Value -replace '\\\\', '\')
            }
        } catch { }
    }
    foreach ($lib in ($libs | ForEach-Object { $_.TrimEnd('\') } | Sort-Object -Unique)) {
        try { $dir = [IO.Path]::Combine($lib, 'steamapps', 'common', $FfxvrGameName) } catch { continue }
        if (Test-FfxvrGame $dir) { return $dir }
    }
    return $null
}

# Is $dir a Fahrenheit folder (bin\fhstage0.exe in it)?
function Test-FfxvrFh([string]$dir) {
    if (-not $dir) { return $false }
    try { return (Test-Path -LiteralPath ([IO.Path]::Combine($dir, 'bin', 'fhstage0.exe'))) } catch { return $false }
}

# Is $p a full path: a drive letter, a colon and a slash ('D:\Games\Fahrenheit'), or a share ('\\server\share\x')? '\foo'
# and 'C:foo' are "rooted" to .NET too, but mean a folder on the current drive, or below that drive's current folder:
# not what an override may be. (tools\selftest-paths.ps1 has the cases.)
function Test-FfxvrFullPath([string]$p) {
    return [bool]("$p" -match '^[A-Za-z]:[\\/]' -or "$p" -match '^[\\/][\\/][^\\/]')
}

# Where Fahrenheit is, for the game folder $Game (may be empty: then only an override can answer). Never exits, never
# writes. Returns an object:
#   Dir       the folder: the override's (as a full path), else <game>\fahrenheit; $null with no override and no game
#   Source    where that came from, for messages: 'the environment variable FFXVR_FH_DIR',
#             '$FfxvrFhOverride in tools\paths.local.ps1' or 'the game folder'
#   Override  $true when FFXVR_FH_DIR or $FfxvrFhOverride named it (FFXVR_FH_DIR wins when both are set)
#   Found     bin\fhstage0.exe is in it
#   Error     '' or, for an override that is not a full path (Test-FfxvrFullPath) or has no bin\fhstage0.exe, the sentence
#             that says so. There is no fall back to <game>\fahrenheit then: the tools stop (Get-FfxvrFh) or report it
#             (check-setup).
function Find-FfxvrFh([string]$Game) {
    $dir = ''; $src = ''
    if ($env:FFXVR_FH_DIR)    { $dir = "$($env:FFXVR_FH_DIR)"; $src = 'the environment variable FFXVR_FH_DIR' }
    elseif ($FfxvrFhOverride) { $dir = "$FfxvrFhOverride";     $src = '$FfxvrFhOverride in tools\paths.local.ps1' }
    if ($src) {
        $dir = $dir.Trim().Trim('"')
        $full = $null; $err = ''
        if (Test-FfxvrFullPath $dir) { try { $full = [IO.Path]::GetFullPath($dir) } catch { $full = $null } }
        if (-not $full) { $err = "$src is '$dir', which is not a full path (such as D:\Games\Fahrenheit)." }
        else {
            if ($full.Length -gt 3) { $full = $full.TrimEnd('\', '/') }   # ('D:\' must stay 'D:\')
            $dir = $full
            if (-not (Test-FfxvrFh $dir)) { $err = "$src is '$dir', but there is no bin\fhstage0.exe in that folder." }
        }
        return [pscustomobject]@{ Dir = $dir; Source = $src; Override = $true; Found = (-not $err); Error = $err }
    }
    $d = $null
    if ($Game) { try { $d = [IO.Path]::Combine($Game, 'fahrenheit') } catch { $d = $null } }
    return [pscustomobject]@{ Dir = $d; Source = 'the game folder'; Override = $false; Found = (Test-FfxvrFh $d); Error = '' }
}

# Fahrenheit's folder for the game folder $Game, for every tool: Find-FfxvrFh's Dir. With no override that is
# <game>\fahrenheit whether Fahrenheit is in it yet or not (the caller checks what it needs there). A wrong override: a
# clear message and exit 1.
function Get-FfxvrFh([string]$Game) {
    $f = Find-FfxvrFh $Game
    if ($f.Error) {
        Write-Host ''
        Write-Host "Fahrenheit was not found: $($f.Error)"
        Write-Host 'Name the folder that has Fahrenheit''s bin folder in it (the one with bin\fhstage0.exe), or remove that setting'
        Write-Host 'to use <game folder>\fahrenheit. Nothing was changed.'
        exit 1
    }
    if (-not $f.Dir) {   # (no game folder and no override: the callers take the game folder from Get-FfxvrGame first)
        Write-Host ''
        Write-Host 'Fahrenheit''s folder could not be worked out: no game folder was given. Nothing was changed.'
        exit 1
    }
    return $f.Dir
}

# The version policy: FFX VR 0.2 and 0.3 need Fahrenheit 1.0.x or 1.1.x ($FfxvrFhSeries); 0.3 points players at 1.1.0
# (built against Fahrenheit.Sdk 1.0.0: above). For fh.dll's ProductVersion ('1.1.0+<commit>'; a source build may have no
# '+<commit>'; the alphas had '1.0.0-alphaNN+<commit>'):
#   tested     a release in $FfxvrFhTested: its version, and its commit (the first 7 characters)    check-setup: PASS
#   supported  any other 1.0.N or 1.1.N: a hotfix release (upstream: always compatible), another    PASS
#              commit, none
#   old        1.0.0-<anything> (every alpha) and anything below 1.0.0                                FAIL: update Fahrenheit
#   untested   1.2 and later, and any other pre-release (of a later 1.0.N, or of 1.1.N)               WARN
#   unknown    empty, or not <number>.<number>.<number>[-<pre-release>]                               WARN
# The cases tools\selftest-paths.ps1 runs on Windows, and tests\pins.py through its Python copy of this function (keep
# the three in step):
#   '1.1.0+c649d2906c51db5f647f0d63c33a7e1bafea777c'  tested        '1.0.0-alpha12+7e85839aaaaaaaa'  old
#   '1.1.0+c649d29'                                   tested        '1.0.0-alpha3'                   old
#   '1.0.0+4892fc6cb28402ca23b23b4f81d9cb02cdcc544b'  tested        '1.0.0-rc1+4892fc6'              old
#   '1.0.0+4892fc6'                                   tested        '0.9.5+abcdef0'                  old
#   ' 1.0.0 + 4892fc6 '                               tested        '1.2.0'                          untested
#   '1.0.0'                                           supported     '2.0.0'                          untested
#   '1.0.0+0123456789abcdef'                          supported     '1.0.1-beta1'                    untested
#   '1.0.1+0123456'                                   supported     '1.1.0-rc1'                      untested
#   '1.0.12'                                          supported     '1.1.0-rc1+c649d29'              untested
#   '1.1.0'                                           supported     ''                               unknown
#   '1.1.0+0123456'                                   supported     '1.0'                            unknown
#   '1.1.3+abcdef0'                                   supported     'banana'                         unknown
#   '1.0.0+c649d29'                                   supported     '1.0.0.0'                        unknown
#   '1.1.0+4892fc6'                                   supported     '1.0.1+4892fc6'                  supported
function Get-FfxvrFhVerdict([string]$ProductVersion) {
    $v, $c = "$ProductVersion" -split '\+', 2
    $v = "$v".Trim(); $c = "$c".Trim()
    $m = [regex]::Match($v, '^(\d{1,5})\.(\d{1,5})\.(\d{1,5})(-.+)?$')
    if (-not $m.Success) { return 'unknown' }
    $maj = [int]$m.Groups[1].Value; $min = [int]$m.Groups[2].Value; $pat = [int]$m.Groups[3].Value
    $pre = $m.Groups[4].Success
    if ($maj -lt 1) { return 'old' }
    if ($maj -eq 1 -and $min -eq 0 -and $pat -eq 0 -and $pre) { return 'old' }
    if ($maj -gt 1 -or $min -gt 1 -or $pre) { return 'untested' }
    $ver = '{0}.{1}.{2}' -f $maj, $min, $pat
    foreach ($t in $FfxvrFhTested) {
        if ($ver -eq $t[0] -and $c -and $c.StartsWith($t[1].Substring(0, 7), [StringComparison]::OrdinalIgnoreCase)) { return 'tested' }
    }
    return 'supported'
}

# What fh.dll in $bin is: Version, Commit (from its ProductVersion, forms above), Verdict (Get-FfxvrFhVerdict), Tested
# (Verdict is 'tested': a release in $FfxvrFhTested), Signed (a Valid Authenticode signature: the official release zip is
# signed by its maintainer; a source build is not signed at all) and a one-line Text. Any other signature status (e.g.
# UnknownError on a PC that could not fetch the signer's root) is shown as it is, not as a source build. $null if there is
# no fh.dll.
function Get-FfxvrFhInfo([string]$bin) {
    $p = $null
    try { $p = [IO.Path]::Combine($bin, 'fh.dll') } catch { return $null }
    if (-not (Test-Path -LiteralPath $p)) { return $null }
    $pv = "$((Get-Item -LiteralPath $p).VersionInfo.ProductVersion)"
    $v, $c = $pv -split '\+', 2
    $c = "$c".Trim()
    $st = 'Unknown'
    try { $st = "$((Get-AuthenticodeSignature -LiteralPath $p).Status)" } catch { $st = 'Unknown' }
    $sig = ($st -eq 'Valid')
    $short = if ($c) { $c.Substring(0, [Math]::Min(7, $c.Length)) } else { 'no commit' }
    $kind  = if ($sig) { 'official release' } elseif ($st -eq 'NotSigned') { 'built from source' } else { "signature: $st" }
    $verdict = Get-FfxvrFhVerdict $pv
    [pscustomobject]@{
        Version = "$v".Trim()
        Commit  = $c
        Verdict = $verdict
        Tested  = [bool]($verdict -eq 'tested')
        Signed  = [bool]$sig
        Text    = "$("$v".Trim()) ($short, $kind)"
    }
}

# How to move an older Fahrenheit in $Fh to $FfxvrFhVersion, as lines for the player (install-mod and check-setup print the
# same steps: for an alpha, which must be updated, and for a 1.0.x, which may be). Nothing here deletes anything: the
# player does step 1.
function Get-FfxvrFhUpdateSteps([string]$Fh) {
    @("1. With the game closed, delete the folder $Fh\bin (only bin: your saves, settings and mods are in the folders next to it, and are kept).",
      "2. Download $FfxvrFhZip from $FfxvrFhUrl (under Assets).",
      "3. Extract it into $Fh\ so that its bin folder becomes $Fh\bin.",
      '4. Run Install.cmd again, then Check setup.cmd, then Play.cmd.')
}

# The managed build's outputs under $SrcMgd (src\managed), for build-mod and package-release: each <ModId>.dll of a
# Release build for $FfxvrTfm (below $SrcMgd: a \bin\ or \artifacts\ folder and a \<FfxvrTfm>\ folder; never a Debug
# one, which Visual Studio can make newer), the folders with a manifest first, then the newest. Only the DLL is matched,
# so the .nupkg / .snupkg that Fahrenheit.Sdk 1.0 packs on every build are never picked up. An empty result when none.
function Get-FfxvrManagedBuilds([string]$SrcMgd, [string]$ModId) {
    $tfm = '*\' + $FfxvrTfm + '\*'
    @(Get-ChildItem -LiteralPath $SrcMgd -Recurse -File -Filter "$ModId.dll" -ErrorAction SilentlyContinue |
      Where-Object { $r = $_.FullName.Substring($SrcMgd.Length)
                     $r -match '\\(bin|artifacts)\\' -and $r -notmatch '\\(debug|dbg)(_[^\\]*)?\\' -and $r -like $tfm } |
      Sort-Object @{ e = { Test-Path -LiteralPath (Join-Path $_.DirectoryName "$ModId.manifest.json") } }, LastWriteTime -Descending)
}

# A PE file's machine type (0x14C x86, 0x8664 x64, 0xAA64 ARM64), or $null when it is not readable as one.
function Get-FfxvrPeMachine([string]$Path) {
    try {
        $fs = New-Object IO.FileStream($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        try {
            $b = New-Object byte[] 64
            if ($fs.Read($b, 0, 64) -lt 64 -or $b[0] -ne 0x4D -or $b[1] -ne 0x5A) { return $null }
            $pe = [BitConverter]::ToInt32($b, 0x3C)
            if ($pe -lt 64 -or $pe -gt 65536) { return $null }
            [void]$fs.Seek($pe, [IO.SeekOrigin]::Begin)
            $h = New-Object byte[] 6
            if ($fs.Read($h, 0, 6) -lt 6 -or $h[0] -ne 0x50 -or $h[1] -ne 0x45 -or $h[2] -ne 0 -or $h[3] -ne 0) { return $null }
            return [int][BitConverter]::ToUInt16($h, 4)
        } finally { $fs.Dispose() }
    } catch { return $null }
}

# The registered .NET install location(s) for $Arch ('x86' or 'x64'): InstallLocation under
# HKLM\SOFTWARE\dotnet\Setup\InstalledVersions\<arch>, read through the registry's 32-bit view (the only view .NET's
# installers write it to; Fahrenheit's mod manager reads the same value), spelled both ways. An empty array when there is
# none (or no registry).
function Get-FfxvrDotnetRegistered([string]$Arch = 'x86') {
    $out = @()
    try {
        $v = (Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\WOW6432Node\dotnet\Setup\InstalledVersions\$Arch" -Name InstallLocation -ErrorAction Stop).InstallLocation
        if ($v) { $out += "$v" }
    } catch { }
    try {
        $bk = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry32)
        try {
            $k = $bk.OpenSubKey("SOFTWARE\dotnet\Setup\InstalledVersions\$Arch")
            if ($k) { try { $v = $k.GetValue('InstallLocation'); if ($v) { $out += "$v" } } finally { $k.Dispose() } }
        } finally { $bk.Dispose() }
    } catch { }
    return ,$out
}

# The .NET $FfxvrDotnetMajor runtimes for $Arch, 'x86' (what the game loads) or 'x64' (Fahrenheit's launcher and mod manager);
# install-mod.ps1 and check-setup.ps1 look the same way: shared\Microsoft.NETCore.App\<major>.* under each place .NET's host
# looks: for x86 <Program Files (x86)>\dotnet, DOTNET_ROOT(x86), DOTNET_ROOT_X86, DOTNET_ROOT; for x64 <Program Files>\dotnet,
# DOTNET_ROOT_X64, DOTNET_ROOT; and the registered install location for that architecture. $ProgramFiles: the Program Files
# folder to use for it (default: this PC's). A preview (11.0.0-rc...) does not count, nor a runtime whose coreclr.dll is of
# the other architecture (DOTNET_ROOT may name either). Each is its version ('11.0.1'), with the folder after it when that
# is not the Program Files one ('11.0.1 (D:\dotnet-x86)'); an empty array when none is found, $null when there was nowhere
# to look.
function Get-FfxvrDotnet([string]$Arch = 'x86', [string]$ProgramFiles = '') {
    $x64 = ($Arch -eq 'x64')
    $machine = if ($x64) { 0x8664 } else { 0x14C }
    if (-not $ProgramFiles) {
        if ($x64) { $ProgramFiles = $env:ProgramW6432 }   # (the 64-bit Program Files, in a 32-bit PowerShell too; not set on 32-bit Windows)
        else { $ProgramFiles = ${env:ProgramFiles(x86)} }
    }
    $def = $null
    $roots = New-Object System.Collections.Generic.List[string]
    if ($ProgramFiles) { try { $def = [IO.Path]::Combine($ProgramFiles, 'dotnet'); $roots.Add($def) } catch { } }
    $envs = if ($x64) { @($env:DOTNET_ROOT_X64, $env:DOTNET_ROOT) } else { @(${env:DOTNET_ROOT(x86)}, $env:DOTNET_ROOT_X86, $env:DOTNET_ROOT) }
    foreach ($e in $envs) { if ($e) { $roots.Add("$e") } }
    $reg = Get-FfxvrDotnetRegistered $Arch   # (assigned, not @(...): the function returns its array as one object)
    foreach ($r in $reg) { if ($r) { $roots.Add("$r") } }
    if ($roots.Count -eq 0) { return $null }
    $norm = { param($p) try { [IO.Path]::GetFullPath("$p").TrimEnd('\', '/') } catch { "$p".TrimEnd('\', '/') } }   # (Windows: GetFullPath makes / into \)
    $defN = if ($def) { & $norm $def } else { '' }
    $seen = @{}; $found = New-Object System.Collections.Generic.List[string]
    foreach ($r in $roots) {
        $rn = & $norm $r
        if ($seen.ContainsKey($rn.ToLowerInvariant())) { continue }
        $seen[$rn.ToLowerInvariant()] = $true
        $shared = $null
        try { $shared = [IO.Path]::Combine($r, 'shared', 'Microsoft.NETCore.App') } catch { continue }
        foreach ($d in @(Get-ChildItem -LiteralPath $shared -Directory -Filter "$FfxvrDotnetMajor.*" -ErrorAction SilentlyContinue)) {
            if ($d.Name -match '-') { continue }   # a preview
            $m = Get-FfxvrPeMachine ([IO.Path]::Combine($d.FullName, 'coreclr.dll'))
            if ($null -ne $m -and $m -ne $machine) { continue }   # a runtime of the other architecture (or ARM64)
            $found.Add($(if ($rn -ieq $defN) { $d.Name } else { "$($d.Name) ($rn)" }))
        }
    }
    return ,@($found.ToArray())
}

# The Visual C++ Redistributable for $Arch as Windows records it, the values Fahrenheit's mod manager reads:
# HKLM\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\X86 through the registry's 32-bit view (on 64-bit Windows that is
# ...\WOW6432Node\Microsoft\VisualStudio\14.0\VC\Runtimes\X86), ...\Runtimes\X64 through the 64-bit view; the DWORDs
# Installed, Major, Minor and Bld. @{ Installed; Major; Minor; Bld } (a value that is absent: $null), or $null when the key is
# absent or unreadable.
function Get-FfxvrVcRedistRaw([string]$Arch = 'x86') {
    try {
        $view = if ($Arch -eq 'x64') { [Microsoft.Win32.RegistryView]::Registry64 } else { [Microsoft.Win32.RegistryView]::Registry32 }
        $bk = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, $view)
        try {
            $k = $bk.OpenSubKey("SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\$Arch")
            if (-not $k) { return $null }
            try { return @{ Installed = $k.GetValue('Installed'); Major = $k.GetValue('Major'); Minor = $k.GetValue('Minor'); Bld = $k.GetValue('Bld') } }
            finally { $k.Dispose() }
        } finally { $bk.Dispose() }
    } catch { return $null }
}

# Those values against the lowest version Fahrenheit needs ($FfxvrVcMin): 'missing' (no key, Installed is not 1, or a number
# is absent), 'old' (below $Min) or 'ok'. Compared as one version, major.minor.build. (Fahrenheit 1.0.0's mod manager compares
# the three numbers one by one instead, so it would call a later 14.60 with a build number below 37029 too old; we do not
# copy that.) The cases tools\selftest-paths.ps1 runs on Windows, and tests\pins.py through its Python copy of this
# function (keep the three in step), with $Min = '14.52.37029':
#   no key                        missing        Installed 1, 14.52.37029   ok
#   Installed 0, 14.52.37029      missing        Installed 1, 14.52.37030   ok
#   Installed 1, no Bld           missing        Installed 1, 14.60.100     ok
#   Installed 1, 14.52.37028      old            Installed 1, 15.0.0        ok
#   Installed 1, 14.51.99999      old            Installed 1, 14.44.35211   old
#   Installed 1, 13.99.99999      old            Installed 1, 14.100.0      ok
function Get-FfxvrVcState($Raw, [string]$Min = $FfxvrVcMin) {
    if ($null -eq $Raw) { return 'missing' }
    if ($null -eq $Raw.Installed -or $null -eq $Raw.Major -or $null -eq $Raw.Minor -or $null -eq $Raw.Bld) { return 'missing' }
    try {
        if ([int]$Raw.Installed -ne 1) { return 'missing' }
        $have = [version]('{0}.{1}.{2}' -f [int]$Raw.Major, [int]$Raw.Minor, [int]$Raw.Bld)
        if ($have -lt ([version]$Min)) { return 'old' }
        return 'ok'
    } catch { return 'missing' }
}

# The Visual C++ Redistributable for $Arch: State (Get-FfxvrVcState) and Version ('14.52.37029'; '' when missing).
function Get-FfxvrVcRedist([string]$Arch = 'x86') {
    $raw = Get-FfxvrVcRedistRaw $Arch
    $state = Get-FfxvrVcState $raw
    $ver = ''
    if ($state -ne 'missing') { $ver = '{0}.{1}.{2}' -f $raw.Major, $raw.Minor, $raw.Bld }
    return [pscustomobject]@{ State = $state; Version = $ver }
}

# The four things Fahrenheit 1.0 needs installed, as install-mod.ps1 (its offer) and check-setup.ps1 report them. Each:
#   Key       'dotnet-x86', 'dotnet-x64', 'vc-x86', 'vc-x64'
#   Short     for the lists: '.NET 11 x86', '.NET 11 x64', 'Visual C++ x86', 'Visual C++ x64'
#   Name      in sentences: '.NET 11 runtime, x86 (32-bit)', 'Visual C++ Redistributable, x64 (64-bit)', ...
#   Required  $true for the x86 ones (the game is 32-bit: without them Fahrenheit and its mods do not load); $false for the
#             x64 ones (only Fahrenheit's own launcher fhstart.exe and its mod manager fhmodmgr.exe need them)
#   State     'ok'; 'missing'; 'old' (Visual C++ only: installed, but below $FfxvrVcMin); 'unknown' (.NET only: nowhere to look)
#   Found     what is there, for the lists: '11.0.1', '14.52.37029', '14.44.35211 (too old: 14.52.37029 or later is needed)', 'NOT FOUND'
#   Winget    the arguments of the winget command that installs it (without the --accept switches)
#   Url       where to get it by hand
#   Pick      what to pick on that page
# $ProgramFilesX86 / $ProgramFiles64: Get-FfxvrDotnet's $ProgramFiles for each architecture (default: this PC's).
function Get-FfxvrPrereqs([string]$ProgramFilesX86 = '', [string]$ProgramFiles64 = '') {
    $out = @()
    $netUrl = "https://dotnet.microsoft.com/download/dotnet/$FfxvrDotnetMajor.0"
    $vcUrl = 'https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist'
    foreach ($arch in 'x86', 'x64') {
        $bits = if ($arch -eq 'x64') { '64-bit' } else { '32-bit' }
        $pf = if ($arch -eq 'x64') { $ProgramFiles64 } else { $ProgramFilesX86 }
        $rt = Get-FfxvrDotnet $arch $pf
        $state = if ($null -eq $rt) { 'unknown' } elseif ($rt.Count -gt 0) { 'ok' } else { 'missing' }
        $found = if ($state -eq 'ok') { $rt -join ', ' } elseif ($state -eq 'unknown') { 'could not be checked here' } else { 'NOT FOUND' }
        $out += [pscustomobject]@{
            Key = "dotnet-$arch"; Short = ".NET $FfxvrDotnetMajor $arch"; Name = ".NET $FfxvrDotnetMajor runtime, $arch ($bits)"; Required = ($arch -eq 'x86'); State = $state; Found = $found
            Winget = @('install', '--id', "Microsoft.DotNet.Runtime.$FfxvrDotnetMajor", '--architecture', $arch, '-e', '--source', 'winget')
            Url = $netUrl; Pick = "`".NET Runtime`", Windows $arch"
        }
    }
    foreach ($arch in 'x86', 'x64') {
        $bits = if ($arch -eq 'x64') { '64-bit' } else { '32-bit' }
        $vc = Get-FfxvrVcRedist $arch
        $found = if ($vc.State -eq 'ok') { $vc.Version } elseif ($vc.State -eq 'old') { "$($vc.Version) (too old: $FfxvrVcMin or later is needed)" } else { 'NOT FOUND' }
        $out += [pscustomobject]@{
            Key = "vc-$arch"; Short = "Visual C++ $arch"; Name = "Visual C++ Redistributable, $arch ($bits)"; Required = ($arch -eq 'x86'); State = $vc.State; Found = $found
            Winget = @('install', '--id', "Microsoft.VCRedist.2015+.$arch", '-e', '--source', 'winget')
            Url = $vcUrl; Pick = "the latest Visual C++ Redistributable, $arch"
        }
    }
    return $out   # (four objects: callers take them with @(Get-FfxvrPrereqs))
}

# The game folder, or a clear message and exit.
function Get-FfxvrGame {
    $dir = Find-FfxvrGame
    if ($dir) { return $dir }
    Write-Host ''
    Write-Host "Could not find the game ($FfxvrGameName, FFX.exe)."
    Write-Host 'Tell the scripts where it is, either way:'
    Write-Host "  - set FFXVR_GAME_DIR, e.g.  `$env:FFXVR_GAME_DIR = 'D:\SteamLibrary\steamapps\common\$FfxvrGameName'"
    Write-Host "  - or create tools\paths.local.ps1 with the line"
    Write-Host "        `$FfxvrGameOverride = 'D:\SteamLibrary\steamapps\common\$FfxvrGameName'"
    exit 1
}

# One log line, on screen and appended to $Path as UTF-8 without BOM (Tee-Object in 5.1 writes
# UTF-16). $Path must be absolute: AppendAllText ignores the PowerShell location. A failed log
# write never stops the script.
function Write-FfxvrLog([string]$Path, $Text) {
    $s = "$Text"
    Write-Host $s
    if ($Path) { try { [IO.File]::AppendAllText($Path, $s + "`r`n", $FfxvrUtf8) } catch { } }
}

# Running game processes (files in the game folder are locked while they run).
function Get-FfxvrGameProcess([string[]]$Names = @('FFX', 'fhstage0')) {
    @(Get-Process -Name $Names -ErrorAction SilentlyContinue)
}

# The game, Fahrenheit's stage 0 and Fahrenheit's mod manager: what must be closed while a tool changes the mods folder or
# the load order. The manager (fhmodmgr.exe, Fahrenheit 1.0) writes mods\loadorder again when Play is pressed in it, from the
# list it read when it started, so a mod installed while it is open would lose its line. Its Mods > Refresh Installed Mods
# (Fahrenheit 1.0.0 src\modmgr\src\ui\menu.cs) reads mods\ and the load order again: the refusal below says to use it.
$FfxvrModExes = @('FFX', 'fhstage0', 'fhmodmgr')

# Stop with a clear message while the game runs (or, when $Names has them, Fahrenheit's mod manager fhmodmgr or its
# launcher fhstart is open). $What names the files that would be in use.
function Assert-FfxvrGameClosed([string]$What = 'its files', [string[]]$Names = @('FFX', 'fhstage0')) {
    $p = Get-FfxvrGameProcess $Names
    if ($p.Count -eq 0) { return }
    $n = @($p | ForEach-Object { $_.ProcessName } | Sort-Object -Unique)
    $own = @('fhmodmgr', 'fhstart')   # Fahrenheit's own programs: not "the game"
    $g = @($n | Where-Object { $own -notcontains $_ })
    $m = @($n | Where-Object { $own -contains $_ })
    Write-Host ''
    if ($g.Count -gt 0) {
        Write-Host ('The game is running (' + (($g | ForEach-Object { "$_.exe" }) -join ', ') + "). Close it first: $What would be in use. Nothing was changed.")
        if ($g -contains 'fhstage0' -and $g -notcontains 'FFX') { Write-Host '  If the game already closed, end fhstage0.exe in Task Manager.' }
    }
    if ($m.Count -gt 0) {
        Write-Host ('Fahrenheit''s mod manager or its launcher is open (' + (($m | ForEach-Object { "$_.exe" }) -join ', ') + '). Close it first: it runs from')
        Write-Host 'Fahrenheit''s folder, and when you press Play in the manager, it writes the load order again from the list it read when'
        Write-Host 'it started (a change made here would be lost). Nothing was changed.'
        Write-Host 'If you use the manager after this tool has run: choose Mods > Refresh Installed Mods in it before you press Play,'
        Write-Host 'so that it reads the mods as they are now (on Play it leaves out of the load order a mod it has not seen).'
    }
    exit 1
}

# Fahrenheit's load order (mods\loadorder: one mod id a line) with the mod id $Id in it, or with -Remove without it, from
# the file's lines $Lines. Fahrenheit 1.0 reads the file with File.ReadAllLines and takes each line as it is, untrimmed
# (its src\core\bootloader.cs); its mod manager compares each line with a mod's id exactly; a blank line stops the game
# from starting (it is taken for a mod with no name). So: a line that is $Id once trimmed (in any letter case) is ours and
# is written back as exactly $Id, once; blank lines are dropped; every other line stays as it is, in its place. A new
# line goes to the end; with -Before <id> it goes before the first line that is that id (trimmed, any letter case), or
# first of all when there is none (the texture pack's line: before ffxvr). The comparisons are ordinal (no culture: an
# id is a folder name, not a word). The caller reads and writes the file as UTF-8 without BOM ([IO.File]::ReadAllLines /
# WriteAllLines with $FfxvrUtf8), so another mod's id that is not ASCII survives. Returns an object: Lines (string[]),
# Had ($Id was there), Changed (the file differs from Lines and has to be written), Blank (a blank line was dropped),
# Untidy (our line was not exactly $Id, or was there more than once). The cases tools\selftest-paths.ps1 runs, and
# tests\pins.py through its Python copy (keep the three in step); _ stands for a space, | separates lines; "before" is
# the id 'pack' added with -Before 'ffxvr', the others are the id 'ffxvr':
#   add     (no lines)            ->  ffxvr                 Had no    Changed yes
#   add     ffxvr                 ->  ffxvr                 Had yes   Changed no
#   add     other|ffxvr           ->  other|ffxvr           Had yes   Changed no
#   add     other                 ->  other|ffxvr           Had no    Changed yes
#   add     ffxvr_|other          ->  ffxvr|other           Had yes   Changed yes
#   add     _FFXVR|other|ffxvr    ->  ffxvr|other           Had yes   Changed yes
#   add     other||ffxvr          ->  other|ffxvr           Had yes   Changed yes
#   add     _other_|ffxvr         ->  _other_|ffxvr         Had yes   Changed no
#   remove  other|ffxvr_          ->  other                 Had yes   Changed yes
#   remove  other                 ->  other                 Had no    Changed no
#   remove  ffxvr                 ->  (no lines)            Had yes   Changed yes
#   remove  ffxvr|other|FFXVR     ->  other                 Had yes   Changed yes
#   before  other|ffxvr           ->  other|pack|ffxvr      Had no    Changed yes
#   before  ffxvr                 ->  pack|ffxvr            Had no    Changed yes
#   before  other                 ->  pack|other            Had no    Changed yes
#   before  (no lines)            ->  pack                  Had no    Changed yes
#   before  ffxvr|pack            ->  ffxvr|pack            Had yes   Changed no
#   before  other|_FFXVR|pack_    ->  other|_FFXVR|pack     Had yes   Changed yes
#   before  other|_FFXVR          ->  other|pack|_FFXVR     Had no    Changed yes
function Get-FfxvrLoadOrder([string[]]$Lines, [string]$Id, [switch]$Remove, [string]$Before = '') {
    $out = New-Object System.Collections.Generic.List[string]
    $had = $false; $changed = $false; $blank = $false; $untidy = $false
    foreach ($l in $Lines) {   # (not @($Lines): that would make one empty line of a $null)
        $t = "$l".Trim()
        if ($t.Length -eq 0) { $blank = $true; $changed = $true; continue }                                      # a blank line: dropped
        if (-not [string]::Equals($t, $Id, [StringComparison]::OrdinalIgnoreCase)) { $out.Add("$l"); continue }   # another mod's line: as it is
        if ($had) { $untidy = $true; $changed = $true; continue }                                                # ours a second time: dropped
        $had = $true
        if ($Remove) { $changed = $true; continue }                                                              # ours, taken out
        if (-not [string]::Equals("$l", $Id, [StringComparison]::Ordinal)) { $untidy = $true; $changed = $true }  # 'ffxvr ', 'FFXVR': back as exactly the id
        $out.Add($Id)
    }
    if (-not $Remove -and -not $had) {
        $at = $out.Count
        if ($Before) {
            $at = 0
            for ($i = 0; $i -lt $out.Count; $i++) {
                if ([string]::Equals($out[$i].Trim(), $Before, [StringComparison]::OrdinalIgnoreCase)) { $at = $i; break }
            }
        }
        $out.Insert($at, $Id)
        $changed = $true
    }
    return [pscustomobject]@{ Lines = $out.ToArray(); Had = $had; Changed = $changed; Blank = $blank; Untidy = $untidy }
}

# Two of FFX-60fps's rows in fps60.ini, the file next to FFX.exe, that FFX VR wants off (0 under [rows]):
# - CFG-MENU (its own rows in the game's Config page). With the row on (FFX-60fps's default in every version, and the
#   shipped fps60.ini has no CFG-MENU line), FFX-60fps 0.5 and later install it from their own startup thread and read
#   the game's text language there; under Fahrenheit that happens before the game itself has started (Fahrenheit holds
#   the game's entry point while it loads .NET and the mods), which leaves the game's logger broken, and the game closes
#   at startup (0xC0000005). CFG-MENU=0 under [rows] avoids it; what goes is FFX-60fps's rows in the Config page (its
#   settings stay in fps60.ini). FFX VR is not in that path.
# - PERF-002 (0.3.0-alpha.1): step the frame rate down (90 -> 60, ... -> stock 30) when the PC seems not to hold it,
#   retrying later. On by default in every version (0.1 to 0.13: its row's default is 1, and the shipped fps60.ini has
#   PERF-002=1 under [rows]). In VR it reads the wrong thing: the game's frames are paced by the headset's frame waits,
#   so it measured the rate as not held, blamed "a frame cap outside the game" and held 60 fps through battles on the
#   owner's PC. PERF-002=0 keeps the rate FFX-60fps was set to (FFX VR's own slow-GPU guard handles a slow PC).
# FFX-60fps reads both with GetPrivateProfileStringA into a 64-byte buffer, then strtol(base 0) (its src/x/config.cpp,
# ini_int and config_row, the same from 0.5 to 0.13 and on its main), so these read them as Windows' ini reader does.
# Windows' code is not public: the rules below are Wine's reader and the Windows behaviour known from reports, and where
# Windows could still differ the answer leans to "not off" (the worst case is one <row>=0 line too many). They are
# written for CFG-MENU; PERF-002 is read the same way, its name in place of CFG-MENU:
# - lines end at CRLF, LF or CR; spaces and tabs around a line, a key or a value do not count;
# - a line [name] starts a section: the last ] on the line ends the name, the rest of the line does not count, and a
#   line that starts with [ but has no ] is not a section line. Only the FIRST section named rows counts (any letter
#   case; "[ rows ]", with spaces inside, is another name: Wine keeps them). A UTF-8 BOM is not skipped, so a first
#   line "<BOM>[rows]" is not a section line (Windows' reader misses a first section after a BOM);
# - in that section only the FIRST CFG-MENU key counts (any letter case; a line CFG-MENU with no = is that key, empty;
#   CFG-MENU-SCROLL is another key; ;CFG-MENU=0 and #CFG-MENU=0 are keys of other names, so comments need no rule);
# - one matching pair of quotes around the value goes; then the value is a number as Visual C++'s strtol reads it:
#   0, 00, 08 (0, then a digit octal does not have), 0x0, -0, "0", ' 0' and "0 ; note" are 0, off; 1, 2, 0x10 are on;
#   empty, off, "0 (one quote) and 0x with no hex digit after it are not a number, so FFX-60fps uses its default: on.
#   No CFG-MENU line is that default too. (A value over 63 characters, cut by the buffer, is not modelled: not off.)
# $Text is the file's bytes as ISO-8859-1 (one char a byte: Read-FfxvrFps60Ini), so a change is written back byte for
# byte (WriteAllBytes with the same encoding): only the one line changes or is added, everything else stays as it was.
#   Get-FfxvrFps60Row $Text $Row     -> State (off | on | unset: no line, or a value that is not a number), Found (a
#                                       $Row line in [rows]), Value (as written), Rows (a [rows] section), and the
#                                       lines (Bodies, Eols) with KeyAt / RowsAt (-1: none), for the next one
#   Set-FfxvrFps60RowOff $Text $Row  -> Text, Changed, How: already (off: the text as it was) | changed (that line
#                                       becomes exactly <Row>=0, its line end kept) | added (a <Row>=0 line right
#                                       after the [rows] line) | section ([rows] and <Row>=0 at the end, read first
#                                       by Windows when no earlier line is a [rows] it reads). A new line ends like the
#                                       line before it, else like the file's first line, else CRLF.
#   Get-FfxvrFps60CfgMenu / Set-FfxvrFps60CfgMenuOff $Text, Get-FfxvrFps60Perf002 / Set-FfxvrFps60Perf002Off $Text: the
#   two for CFG-MENU and for PERF-002. Setting both is two calls, one after the other, on the same text.
# The cases tools\selftest-paths.ps1 runs, and tests\pins.py through its Python copy (keep the three in step). In the
# text | is CRLF, ~ is LF, _ a space, > a tab, ^ a UTF-8 BOM; (empty) is an empty file; = is "unchanged":
#   cfgmenu  [rows]|CFG-MENU=0|                    off    =
#   cfgmenu  [rows]|CFG-MENU=1|                    on     [rows]|CFG-MENU=0|
#   cfgmenu  [rows]|CFG-MENU=2|                    on     [rows]|CFG-MENU=0|
#   cfgmenu  [rows]|SMOOTH=1|                      unset  [rows]|CFG-MENU=0|SMOOTH=1|
#   cfgmenu  [fps60]|fps=90|                       unset  [fps60]|fps=90|[rows]|CFG-MENU=0|
#   cfgmenu  [fps60]~fps=90                        unset  [fps60]~fps=90~[rows]~CFG-MENU=0~
#   cfgmenu  [ROWS]~__cfg-menu_=_0__;off~          off    =
#   cfgmenu  >[rows]>|CFG-MENU>=>1|                on     >[rows]>|CFG-MENU=0|
#   cfgmenu  [_rows_]|CFG-MENU=0|                  unset  [_rows_]|CFG-MENU=0|[rows]|CFG-MENU=0|
#   cfgmenu  [rows]_;_x|CFG-MENU=0|                off    =
#   cfgmenu  [rows|CFG-MENU=0|                     unset  [rows|CFG-MENU=0|[rows]|CFG-MENU=0|
#   cfgmenu  [rows]|[x|CFG-MENU=0|                 off    =
#   cfgmenu  [rows]|;CFG-MENU=0|#CFG-MENU=0|       unset  [rows]|CFG-MENU=0|;CFG-MENU=0|#CFG-MENU=0|
#   cfgmenu  [rows]|CFG-MENU-SCROLL=0|CFG-MENU=1   on     [rows]|CFG-MENU-SCROLL=0|CFG-MENU=0
#   cfgmenu  [fps60]|CFG-MENU=0|[rows]|SMOOTH=1|   unset  [fps60]|CFG-MENU=0|[rows]|CFG-MENU=0|SMOOTH=1|
#   cfgmenu  [rows]|SMOOTH=1|[fps60]|fps=90|       unset  [rows]|CFG-MENU=0|SMOOTH=1|[fps60]|fps=90|
#   cfgmenu  [rows]|SMOOTH=1|[rows]|CFG-MENU=0|    unset  [rows]|CFG-MENU=0|SMOOTH=1|[rows]|CFG-MENU=0|
#   cfgmenu  [rows]|CFG-MENU=0|[rows]|CFG-MENU=1|  off    =
#   cfgmenu  [rows]|CFG-MENU=off|                  unset  [rows]|CFG-MENU=0|
#   cfgmenu  [rows]|CFG-MENU=|                     unset  [rows]|CFG-MENU=0|
#   cfgmenu  [rows]|CFG-MENU|CFG-MENU=0|           unset  [rows]|CFG-MENU=0|CFG-MENU=0|
#   cfgmenu  [rows]|CFG-MENU=0x0|                  off    =
#   cfgmenu  [rows]|CFG-MENU=08|                   off    =
#   cfgmenu  [rows]|CFG-MENU=0x10|                 on     [rows]|CFG-MENU=0|
#   cfgmenu  [rows]|CFG-MENU=0x|                   unset  [rows]|CFG-MENU=0|
#   cfgmenu  [rows]|CFG-MENU="0"|                  off    =
#   cfgmenu  [rows]|CFG-MENU="_0"|                 off    =
#   cfgmenu  [rows]|CFG-MENU="0|                   unset  [rows]|CFG-MENU=0|
#   cfgmenu  [rows]|CFG-MENU=1|CFG-MENU=0|         on     [rows]|CFG-MENU=0|CFG-MENU=0|
#   cfgmenu  [rows]~CFG-MENU=1|x=1~                on     [rows]~CFG-MENU=0|x=1~
#   cfgmenu  (empty)                               unset  [rows]|CFG-MENU=0|
#   cfgmenu  [rows]                                unset  [rows]|CFG-MENU=0
#   cfgmenu  ^[rows]|CFG-MENU=0|                   unset  ^[rows]|CFG-MENU=0|[rows]|CFG-MENU=0|
#   cfgmenu  ^;x|[rows]|CFG-MENU=0|                off    =
# PERF-002 (its own name, and the shipped file's layout; the same table runs in the same two places):
#   perf002  [rows]|PERF-002=0|                         off    =
#   perf002  [rows]|PERF-002=1|                         on     [rows]|PERF-002=0|
#   perf002  [rows]|SMOOTH=1|DEV-TURBO=1|PERF-002=1|    on     [rows]|SMOOTH=1|DEV-TURBO=1|PERF-002=0|
#   perf002  [rows]|PERF-002-FPS=55|PERF-002=1|         on     [rows]|PERF-002-FPS=55|PERF-002=0|
#   perf002  [rows]|PERF-002-FPS=0|                     unset  [rows]|PERF-002=0|PERF-002-FPS=0|
#   perf002  [rows]|CFG-MENU=0|                         unset  [rows]|PERF-002=0|CFG-MENU=0|
#   perf002  [rows]|CFG-MENU=0|PERF-002=1|              on     [rows]|CFG-MENU=0|PERF-002=0|
#   perf002  [rows]~perf-002_=_0_;_VR~                  off    =
#   perf002  [fps60]|PERF-002=0|[rows]|PERF-002=1|      on     [fps60]|PERF-002=0|[rows]|PERF-002=0|
#   perf002  [fps60]|fps=90|                            unset  [fps60]|fps=90|[rows]|PERF-002=0|
#   perf002  (empty)                                    unset  [rows]|PERF-002=0|
function Get-FfxvrFps60Row([string]$Text, [string]$Row) {
    $bodies = New-Object System.Collections.Generic.List[string]
    $eols = New-Object System.Collections.Generic.List[string]
    foreach ($m in [regex]::Matches($Text, '[^\r\n]*(?:\r\n|\n|\r)|[^\r\n]+')) {
        $body = $m.Value.TrimEnd([char[]]"`r`n")
        $bodies.Add($body)
        $eols.Add($m.Value.Substring($body.Length))
    }
    $ws = [char[]]" `t"
    $rowsAt = -1
    $keyAt = -1
    $value = ''
    $inRows = $false
    for ($i = 0; $i -lt $bodies.Count; $i++) {
        $t = $bodies[$i].Trim($ws)
        $close = $t.LastIndexOf([char]']')
        if ($t.Length -gt 0 -and $t[0] -eq '[' -and $close -gt 0) {
            $inRows = $false
            $name = $t.Substring(1, $close - 1)
            if ($rowsAt -lt 0 -and [string]::Equals($name, 'rows', [StringComparison]::OrdinalIgnoreCase)) { $inRows = $true; $rowsAt = $i }
            continue
        }
        if (-not $inRows -or $keyAt -ge 0) { continue }
        $eq = $t.IndexOf([char]'=')
        $key = $t
        if ($eq -ge 0) { $key = $t.Substring(0, $eq) }
        if ([string]::Equals($key.Trim($ws), $Row, [StringComparison]::OrdinalIgnoreCase)) {
            $keyAt = $i
            if ($eq -ge 0) { $value = $t.Substring($eq + 1).Trim($ws) }
        }
    }
    $state = 'unset'
    if ($keyAt -ge 0) {
        $v = $value
        if ($v.Length -ge 2 -and ($v[0] -eq '"' -or $v[0] -eq "'") -and $v[$v.Length - 1] -eq $v[0]) { $v = $v.Substring(1, $v.Length - 2) }
        $n = [regex]::Match($v, '^[ \t]*[+-]?(0[xX][0-9A-Fa-f]+|0[xX]|0[0-7]*|[1-9])')
        if ($n.Success -and -not [regex]::IsMatch($n.Groups[1].Value, '^0[xX]$')) {
            $state = 'on'
            if ([regex]::IsMatch($n.Groups[1].Value, '^0[xX]?0*$')) { $state = 'off' }
        }
    }
    return [pscustomobject]@{ State = $state; Found = ($keyAt -ge 0); Value = $value; Rows = ($rowsAt -ge 0); KeyAt = $keyAt; RowsAt = $rowsAt; Bodies = $bodies.ToArray(); Eols = $eols.ToArray() }
}
function Set-FfxvrFps60RowOff([string]$Text, [string]$Row) {
    $r = Get-FfxvrFps60Row $Text $Row
    if ($r.State -eq 'off') { return [pscustomobject]@{ Text = $Text; Changed = $false; How = 'already' } }
    $b = New-Object System.Collections.Generic.List[string]
    $e = New-Object System.Collections.Generic.List[string]
    foreach ($x in $r.Bodies) { $b.Add($x) }
    foreach ($x in $r.Eols) { $e.Add($x) }
    $eol = "`r`n"
    $m = [regex]::Match($Text, '\r\n|\n|\r')
    if ($m.Success) { $eol = $m.Value }
    $line = "$Row=0"
    if ($r.Found) {
        $b[$r.KeyAt] = $line
        $how = 'changed'
    } elseif ($r.Rows) {
        $at = $r.RowsAt
        if ($e[$at] -eq '') { $e[$at] = $eol; $b.Insert($at + 1, $line); $e.Insert($at + 1, '') }   # [rows] was the last line, with no line end
        else { $b.Insert($at + 1, $line); $e.Insert($at + 1, $e[$at]) }
        $how = 'added'
    } else {
        if ($e.Count -gt 0 -and $e[$e.Count - 1] -eq '') { $e[$e.Count - 1] = $eol }
        $b.Add('[rows]'); $e.Add($eol); $b.Add($line); $e.Add($eol)
        $how = 'section'
    }
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt $b.Count; $i++) { [void]$sb.Append($b[$i]); [void]$sb.Append($e[$i]) }
    $new = $sb.ToString()
    return [pscustomobject]@{ Text = $new; Changed = ($new -cne $Text); How = $how }
}
# (In the two above, $Row is the row's name: PowerShell's variable names ignore letter case, so a local may never be
# called $row.)
function Get-FfxvrFps60CfgMenu([string]$Text) { return (Get-FfxvrFps60Row $Text 'CFG-MENU') }
function Set-FfxvrFps60CfgMenuOff([string]$Text) { return (Set-FfxvrFps60RowOff $Text 'CFG-MENU') }
function Get-FfxvrFps60Perf002([string]$Text) { return (Get-FfxvrFps60Row $Text 'PERF-002') }
function Set-FfxvrFps60Perf002Off([string]$Text) { return (Set-FfxvrFps60RowOff $Text 'PERF-002') }
# fps60.ini's text for the functions above: @{ Text; Utf16; Error }. ISO-8859-1 (one char a byte: written back byte for byte),
# or, for a file that starts with a UTF-16 BOM or has a zero byte (UTF-16 with no BOM), its decoded text with Utf16 set
# (read, never edited: the editors refuse it). Error (and Text $null) when the file cannot be read.
function Read-FfxvrFps60Ini([string]$Path) {
    try { $bytes = [IO.File]::ReadAllBytes($Path) }
    catch { return [pscustomobject]@{ Text = $null; Utf16 = $false; Error = "$($_.Exception.Message)" } }
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) { return [pscustomobject]@{ Text = [Text.Encoding]::Unicode.GetString($bytes, 2, $bytes.Length - 2); Utf16 = $true; Error = '' } }
    if ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) { return [pscustomobject]@{ Text = [Text.Encoding]::BigEndianUnicode.GetString($bytes, 2, $bytes.Length - 2); Utf16 = $true; Error = '' } }
    if ($bytes -contains [byte]0) { return [pscustomobject]@{ Text = [Text.Encoding]::Unicode.GetString($bytes); Utf16 = $true; Error = '' } }
    return [pscustomobject]@{ Text = [Text.Encoding]::GetEncoding(28591).GetString($bytes); Utf16 = $false; Error = '' }
}

# Stop with a clear message when this user can't write to $Dir (or, if it doesn't exist yet, to
# its nearest existing parent).
function Assert-FfxvrWritable([string]$Dir) {
    while ($Dir -and -not (Test-Path -LiteralPath $Dir)) { $Dir = Split-Path $Dir }
    if (-not $Dir) { return }
    $probe = [IO.Path]::Combine($Dir, ".ffxvr-write-test-$PID")
    try { [IO.File]::WriteAllText($probe, '') }
    catch [UnauthorizedAccessException] {
        Write-Host ''
        Write-Host "Windows denied write access to: $Dir"
        Write-Host 'Do not run as administrator (Fahrenheit refuses to start elevated, and it and the mod write their'
        Write-Host 'settings, state and logs there while you play). Check that folder''s permissions, or move the game to a'
        Write-Host 'Steam library on another drive (Steam: the game > Properties > Installed Files > Move install folder).'
        exit 1
    }
    catch {
        $m = if ($_.Exception.InnerException) { $_.Exception.InnerException.Message } else { $_.Exception.Message }
        Write-Host ''
        Write-Host "Can't write to ${Dir}: $m"
        exit 1
    }
    try { [IO.File]::Delete($probe) } catch { }      # an AV scan holding the new file is not a write problem
}

# Newest ffx_* save in a Steam account folder (MinValue when none). Sort-Object, not
# Measure-Object -Maximum, which only takes numbers in 5.1.
function Get-FfxvrNewestSave([string]$AccountDir) {
    $n = Get-ChildItem -LiteralPath ([IO.Path]::Combine($AccountDir, 'FINAL FANTASY X')) -File -Filter 'ffx_*' -ErrorAction SilentlyContinue |
         Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($n) { return $n.LastWriteTime } else { return [datetime]::MinValue }
}

# The Steam save folder (...\FINAL FANTASY X): directly in the game's Documents folder, or in a
# numbered Steam-account folder. With several accounts, says which one is used and how to choose.
function Get-FfxvrSteamSaveDir([string]$Account = '') {
    $root = [IO.Path]::Combine([Environment]::GetFolderPath('MyDocuments'), 'SQUARE ENIX', 'FINAL FANTASY X&X-2 HD Remaster')
    $direct = [IO.Path]::Combine($root, 'FINAL FANTASY X')
    if (-not $Account -and (Test-Path -LiteralPath $direct)) { return $direct }
    $accts = @(Get-ChildItem -LiteralPath $root -Directory -ErrorAction SilentlyContinue |
               Where-Object { Test-Path -LiteralPath ([IO.Path]::Combine($_.FullName, 'FINAL FANTASY X')) } |
               Sort-Object { Get-FfxvrNewestSave $_.FullName } -Descending)
    if ($Account) { $accts = @($accts | Where-Object { $_.Name -eq $Account }) }
    if ($accts.Count -eq 0) { return $null }
    if ($accts.Count -gt 1) {
        Write-Host 'Several Steam accounts have FFX saves (newest save):'
        foreach ($a in $accts) { Write-Host ('  {0}  {1:yyyy-MM-dd HH:mm}' -f $a.Name, (Get-FfxvrNewestSave $a.FullName)) }
        Write-Host "Using $($accts[0].Name). Pass -SteamId <number> to choose."
    }
    return [IO.Path]::Combine($accts[0].FullName, 'FINAL FANTASY X')
}
