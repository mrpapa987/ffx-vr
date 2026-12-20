# set-logging.ps1 - switches FFX VR's diagnostics (logs, dumps, diagnostic hooks) on or off in the installed mod's settings.
#
#   -Profile Release   every diagnostic key off (the diag_* keys and vr_hands_debug): what a fresh install has (a small, per-session ffxvr_diag.log of
#                      events and errors only, capped at 4 MB; no periodic lines, no dumps, no diagnostic hooks)
#   -Profile Verbose   more logging for a bug report, nothing else: diag_verbose (the periodic summaries, log cap
#                      64 MB) and diag_load_lines; no extra hooks, patches or samplers (other keys left as they are:
#                      diag_battle, whose log puts a detour on the game's command parser, is never turned on here; in a
#                      Cloister of Trials the read-only sphere research log runs while any diagnostic is on)
#   -Profile Dev       the developer's set on: diag_verbose, diag_build7, diag_load, diag_load_lines,
#                      diag_cluster_bytes, diag_va_log, diag_transition, diag_load_prof=2, diag_crash_lastwords (diag_actors, diag_sphere, diag_weapon and diag_battle are left as they are).
#                      These add game hooks, an ntdll patch, a loader sampler and our own last-words crash handlers: for the
#                      developer, not for players (a player's crash report is Fahrenheit's crash log and session logs folder)
#   -GameDir <folder>  the game folder (the one with FFX.exe); otherwise found as every script does (tools\paths.ps1)
#   -IniPath <file>    edit this settings file instead (a copy, for a test: an old ffxvr.ini or a global state file;
#                      also -SettingsPath)
#   -DryRun            only show what would change
#
# Where the settings are (0.2.0-alpha.1; tools\paths.ps1 Get-FfxvrSettingsFile, by the mod's own rule): in Fahrenheit's
# global state file for the mod, <fahrenheit>\state\global\ffxvr\FFXVR.FFXVRModule; or, on an install the new version has
# not started on yet, still in the old <fahrenheit>\mods\ffxvr\ffxvr.ini, which the mod moves into the global state file at
# its next start (so the change made here goes with it). Before and after that move this script edits the right file.
#
# The file is edited in place: every other line, comment, the order, the line endings and the encoding stay as they
# are; only the settings part is touched (a later [section] of the global state file is left as it is), and a key that is
# missing is added at the end of the settings part. A copy of the file as it was is made first, next to it, as
# <file>.set-logging.bak: one file, replaced at each run that changes something (it differs from the file only in the
# diagnostic keys this run changed, so an older copy adds nothing, and Fahrenheit's state folder does not fill up).
# The game must be closed: the mod holds the global state file open, reads it back and rewrites it while it runs. The
# keys the F8 overlay's Developer tab tags "next launch" (diag_cluster_bytes, diag_va_log, diag_load_prof's probes,
# diag_crash_lastwords) take effect at the next start anyway; the rest would apply at once, but the game is closed here,
# so: the next start.
# Without any settings yet: Release has nothing to do (none = the defaults = all off); Verbose and Dev write a short
# global state file (a [settings] header and every diagnostic key; the mod fills in the rest at its next save).
# A global state file that looks damaged (Test-FfxvrSettingsDamaged) is not touched: start the game once (the mod keeps
# it as <file>.bad and starts from the defaults) or move it aside, then run this again.
#
# Run with:
#   powershell -ExecutionPolicy Bypass -File .\tools\set-logging.ps1 -Profile Release
#   powershell -ExecutionPolicy Bypass -File .\tools\set-logging.ps1 -Profile Verbose
#   powershell -ExecutionPolicy Bypass -File .\tools\set-logging.ps1 -Profile Dev

param(
    [Parameter(Mandatory = $true)] [ValidateSet('Release', 'Verbose', 'Dev')] [string]$Profile,
    [string]$GameDir = '',
    [Alias('SettingsPath')] [string]$IniPath = '',
    [switch]$DryRun
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'paths.ps1')

$newHeader = $false   # a new file gets a [settings] header (the global state file's form)
if ($IniPath) {
    $ini = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($IniPath)   # relative to the PowerShell location
    Write-Host "Logging profile $Profile -> $ini"
} else {
    if ($GameDir) {
        if (-not (Test-FfxvrGame $GameDir)) { Write-Host "No FFX.exe in $GameDir. Pass the game folder (the one with FFX.exe)."; exit 1 }
        $game = $GameDir
    } else { $game = Get-FfxvrGame }
    $fh = Get-FfxvrFh $game   # (Fahrenheit's folder: tools\paths.ps1)
    $sf = Get-FfxvrSettingsFile $fh
    if ($sf.Error) { Write-Host "The settings could not be read: $($sf.Error). Nothing was changed."; exit 1 }
    $ini = $sf.Path
    Write-Host "Logging profile $Profile -> $ini"
    if ($sf.Kind -eq 'ini') { Write-Host '  (the old ffxvr.ini: FFX VR moves it into Fahrenheit''s global state at its next start, with this change in it)' }
    if ($sf.Kind -eq 'damaged') {
        Write-Host '  This settings file looks damaged (not a settings text). Nothing was changed. Start the game once: FFX VR keeps it'
        Write-Host '  as a .bad copy next to it and starts from the defaults. Or, with the game closed, move the file somewhere else.'
        exit 1
    }
    if ($sf.Kind -eq 'none') { $newHeader = $true }
}
$want = [ordered]@{}
foreach ($k in $FfxvrDiagKeys.Keys) { $v = $FfxvrDiagKeys[$k][$Profile]; if ($null -ne $v) { $want[$k] = $v } }

if (-not $DryRun) { Assert-FfxvrGameClosed 'the settings (the mod holds them open, reads them back and rewrites them while the game runs)' }

# ---------------------------------------------------------------- no settings yet
# (an empty global state file, as Fahrenheit makes it at the first start, counts as none: it is written, not edited)
if (-not (Test-Path -LiteralPath $ini) -or ($newHeader -and (Get-Item -LiteralPath $ini).Length -eq 0)) {
    if ($Profile -eq 'Release') {
        Write-Host '  No settings yet: the mod runs on its defaults, which have every diagnostic off. Nothing to change.'
        exit 0
    }
    $dir = Split-Path -Parent $ini
    if ($IniPath) {
        if (-not (Test-Path -LiteralPath $dir)) { Write-Host "  The folder $dir does not exist. Nothing was changed."; exit 1 }
    } else {
        $modDir = [IO.Path]::Combine($fh, 'mods', 'ffxvr')
        if (-not (Test-Path -LiteralPath $modDir)) { Write-Host "  The mod folder $modDir does not exist: install the mod first."; exit 1 }
    }
    # Every diagnostic key (the profile's value, else Release's). Every other key is absent, so the mod uses its defaults for
    # them (a fresh install's: VR hands on, for one).
    $lines = @()
    if ($newHeader) { $lines += '[settings]' }
    $lines += @('# FFX VR settings (ffxvr.ini before 0.2.0-alpha.1). Change them in F8; edit this file by hand only with the game closed.', 'ini_rev=2')
    foreach ($k in $FfxvrDiagKeys.Keys) {
        $v = if ($want.Contains($k)) { $want[$k] } else { $FfxvrDiagKeys[$k]['Release'] }
        $lines += "$k=$v"; Write-Host "  $k = $v (new file)"
    }
    if ($DryRun) { Write-Host 'Dry run: nothing written.'; exit 0 }
    if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }   # (state\global\ffxvr\: Fahrenheit makes it too)
    try { [IO.File]::WriteAllText($ini, (($lines -join "`n") + "`n"), $FfxvrUtf8) }   # as the mod writes it: UTF-8 without BOM, LF
    catch { Write-Host "  Could not write ${ini}: $($_.Exception.Message) (is the game still closing?). Nothing was changed."; exit 1 }
    Write-Host "Written: $ini (the mod fills in every other setting at its next save)."
    exit 0
}

# ---------------------------------------------------------------- read, keeping the encoding
$bytes = $null
try {   # (shared for reading and writing, as the mod's own file is held: tools\paths.ps1 Read-FfxvrSettingsText)
    $rfs = New-Object IO.FileStream($ini, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    try { $bytes = New-Object byte[] $rfs.Length; $got = 0; while ($got -lt $bytes.Length) { $n = $rfs.Read($bytes, $got, $bytes.Length - $got); if ($n -le 0) { break }; $got += $n } }
    finally { $rfs.Dispose() }
} catch { Write-Host "  Could not read ${ini}: $($_.Exception.Message). Nothing was changed."; exit 1 }
$skip = 0
if     ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) { $enc = New-Object Text.UTF8Encoding $true; $skip = 3 }
elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) { $enc = New-Object Text.UnicodeEncoding $false, $true; $skip = 2 }
elseif ($bytes.Length -ge 2 -and $bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF) { $enc = New-Object Text.UnicodeEncoding $true, $true; $skip = 2 }
else {
    $enc = New-Object Text.UTF8Encoding $false, $true    # UTF-8 without BOM (what the mod writes); strict, so ANSI shows up
    try { [void]$enc.GetString($bytes) } catch { $enc = [Text.Encoding]::Default }   # a hand edit saved as ANSI stays ANSI
}
$text = $enc.GetString($bytes, $skip, $bytes.Length - $skip)
if (Test-FfxvrSettingsDamaged $text) {   # (also for -IniPath: the same rule as the mod's)
    Write-Host "  $ini looks damaged (NUL bytes, or not a settings text). Nothing was changed."
    exit 1
}
$nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }

# ---------------------------------------------------------------- edit
# Split on LF only: a CR stays at the end of its line, so joining with LF gives the same bytes back for every line not changed.
$lines = $text -split "`n", 0
$end = (Get-FfxvrSettingsPart $text).End   # only the settings part is edited; a later [section] is left as it is
$seen = @{}
$changes = @()
for ($i = 0; $i -lt $end; $i++) {
    $line = $lines[$i]
    $cr = ''; if ($line.EndsWith("`r")) { $cr = "`r"; $line = $line.Substring(0, $line.Length - 1) }
    $m = [regex]::Match($line, '^(\s*)([^#=\s][^=]*?)(\s*=\s*)(.*?)(\s*)$')
    if (-not $m.Success) { continue }
    $k = $m.Groups[2].Value
    if (-not $want.Contains($k)) { continue }
    $seen[$k] = $true
    $old = $m.Groups[4].Value
    if ($old -eq $want[$k]) { continue }
    $lines[$i] = $m.Groups[1].Value + $k + $m.Groups[3].Value + $want[$k] + $m.Groups[5].Value + $cr
    $changes += "  $k : $old -> $($want[$k])"
}
$add = @()
foreach ($k in $want.Keys) {
    if (-not $seen.ContainsKey($k)) { $add += "$k=$($want[$k])"; $changes += "  $k : (absent) -> $($want[$k]) (added at the end of the settings)" }
}
if ($add.Count -gt 0 -and $end -lt $lines.Count) {
    # Before the first later section: after the settings part's last line that is not blank (its line ending kept)
    $at = $end
    while ($at -gt 0 -and $lines[$at - 1].Trim().Length -eq 0) { $at-- }
    $cr = ''; if ($at -gt 0 -and $lines[$at - 1].EndsWith("`r")) { $cr = "`r" }
    $ins = @($add | ForEach-Object { $_ + $cr })
    $head = @(); if ($at -gt 0) { $head = $lines[0..($at - 1)] }
    $out = (@($head) + $ins + @($lines[$at..($lines.Count - 1)])) -join "`n"
} elseif ($add.Count -gt 0) {
    $out = $lines -join "`n"
    if ($out.Length -gt 0 -and -not $out.EndsWith("`n")) { $out += $nl }
    $out += ($add -join $nl) + $nl
} else { $out = $lines -join "`n" }

if ($changes.Count -eq 0) {
    Write-Host "  Nothing to change: the $Profile values are already set."
} else {
    $changes | ForEach-Object { Write-Host $_ }
}
$on = Get-FfxvrDiagOn $out
Write-Host ('  Diagnostics on afterwards: ' + $(if ($on.Count -gt 0) { $on -join ', ' } else { 'none' }))
if ($changes.Count -eq 0) { exit 0 }
if ($DryRun) { Write-Host 'Dry run: nothing written.'; exit 0 }

# ---------------------------------------------------------------- write
if ((Get-Item -LiteralPath $ini).IsReadOnly) { Write-Host "  $ini is read-only: nothing changed. Clear the read-only flag first."; exit 1 }
$bak = "$ini.set-logging.bak"   # one rolling copy (the header above says why)
if ((Test-Path -LiteralPath $bak -PathType Container)) { Write-Host "  $bak is a folder: nothing changed."; exit 1 }
try {
    if ((Test-Path -LiteralPath $bak) -and (Get-Item -LiteralPath $bak).IsReadOnly) { throw "$bak is read-only" }
    [IO.File]::WriteAllBytes($bak, $bytes)   # (the bytes read above: a copy that cannot fail on a file someone else holds open)
} catch { Write-Host "  Could not write the backup ${bak}: $($_.Exception.Message). Nothing was changed."; exit 1 }
$body = $enc.GetBytes($out)
$pre  = if ($skip -gt 0) { $enc.GetPreamble() } else { @() }
$all  = New-Object byte[] ($pre.Length + $body.Length)
if ($pre.Length -gt 0) { [Array]::Copy($pre, 0, $all, 0, $pre.Length) }
[Array]::Copy($body, 0, $all, $pre.Length, $body.Length)
try { [IO.File]::WriteAllBytes($ini, $all) }
catch { Write-Host "  Could not write ${ini}: $($_.Exception.Message) (is the game still closing?). Nothing was changed; the backup is $bak."; exit 1 }
Write-Host "Backup: $bak"
Write-Host "Done: $($changes.Count) change(s). They take effect at the next game start."
