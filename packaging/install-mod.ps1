# install-mod.ps1 - ships in the FFX VR release zip (as tools\install-mod.ps1).
#
# Copies mod\ffxvr\ from the zip into Fahrenheit's mods folder (<game>\fahrenheit\mods\ffxvr\; a Fahrenheit kept somewhere
# else is named with FFXVR_FH_DIR or $FfxvrFhOverride, tools\paths.ps1) and adds 'ffxvr' to Fahrenheit's load order
# (mods\loadorder; made here when Fahrenheit's zip brought none). Anything else in that folder is kept, so installing a newer
# zip over an older one is safe. Your settings are not in it since 0.2.0-alpha.1: they are in Fahrenheit's global state file
# for the mod, <fahrenheit>\state\global\ffxvr\FFXVR.FFXVRModule, which this script never creates, changes or deletes (only
# -ResetLogging edits it); an old ffxvr.ini is moved there by the mod itself at its next start (tools\paths.ps1
# Get-FfxvrSettingsFile). The shipped hand packs (hands\generic-glove\,
# hands\generic\) are replaced. Your own data is not in the mod folder either since 0.2.0-alpha.2: your own hand packs and the
# FMV depth (made on your PC by import-hands.ps1 and convert-fmv-depth.ps1, private) are in Fahrenheit's state folder for the
# mod, <fahrenheit>\state\global\ffxvr\hands\ and ...\fmvdepth\ (tools\paths.ps1 Get-FfxvrPlayerDir), which this script never
# deletes or changes; the mod moves them there from the mod folder at its next start. While some are still in the mod folder
# (an older install), they are never touched either: not even -Uninstall -Purge deletes them. The optional target art
# (ffxvr-target-art-<version>.zip extracted into the same folder as this zip: mod\ffxvr\art\targets\ and art\odbar\) is copied
# when it is there; an installed art\ folder is never deleted by an install whose zip has none (only -Uninstall -Purge deletes it).
# It also checks what the mod needs at run time and says what is missing. It does not install when Fahrenheit is missing or
# older than 1.0.0 (an alpha: it prints the update steps; 1.0.x and 1.1.x install, 1.1.0 is recommended), or when an x86 prerequisite is missing (the .NET 11 x86 runtime,
# the Visual C++ Redistributable x86 14.52.37029 or later: the mod could not load). The x64 ones (.NET 11 x64, Visual C++
# x64) are only a warning: only Fahrenheit's own launcher and mod manager need them. Everything missing of the four is
# offered for install with winget in one prompt. It does not run while the game, Fahrenheit's stage 0 or Fahrenheit's mod
# manager (fhmodmgr.exe: it would overwrite the load order) is running. It never deletes or changes Fahrenheit's own files.
# With FFX-60fps installed and its CFG-MENU row on (its default), it explains why that closes the game at startup under
# Fahrenheit, and with its PERF-002 row on (its default too) why that steps the frame rate down in VR, and offers to set
# CFG-MENU=0 and PERF-002=0 in fps60.ini in one question (-SetFps60CfgMenuOff, -SetFps60Perf002Off, below); nothing else
# of FFX-60fps is touched.
# It ends with tools\check-setup.ps1's full list (Check setup.cmd).
#
#   -Uninstall     remove the mod's files and its load-order line (logs, captures and your own hand packs are kept, and
#                  listed; so are your settings, own hand packs and FMV depth in Fahrenheit's state folder: the end of the
#                  output says where)
#   -Purge         with -Uninstall: also delete the rest of the mod folder (logs, captures, ffxvr.ini.migrated, the
#                  optional art), except what is yours: fmvdepth\ (FMV depth made on this PC: hours to remake) and your own
#                  hand pack folders under hands\ (from an older install, not moved yet) are kept and named, and so are an
#                  old ffxvr.ini the mod has not moved yet and a developer's bone_labels.txt. Fahrenheit's state folder (your settings, own hand packs and FMV
#                  depth) is never deleted here: the output says where it is; delete what you no longer want there yourself,
#                  with the game closed
#   -ResetLogging  set every diagnostic in the settings to off (tools\set-logging.ps1 -Profile Release, on the file
#                  Get-FfxvrSettingsFile names; a copy, <file>.set-logging.bak, is made first). A fresh install needs nothing: its
#                  defaults are all off.
#   -DeleteLogs    delete the mod's own old logs, dumps and captures from the mod folder (since 0.2.0-alpha.1 its logs are
#                  written into Fahrenheit's logs\<session>\ folders instead, which Fahrenheit leaves for you to delete;
#                  what is left in the mod folder: captures, and logs from older versions: ffxvr_*.log,
#                  ffxvr_cbdump_*.txt, img_*.bmp, seq_*.bmp, ui_atlas_*.dds, battle_atlas.dds, ffxvr_bones_*.bin: the
#                  list is $FfxvrLogPatterns in paths.ps1), listing each with its size. Settings and other files are kept.
#   -Force         install even though Fahrenheit or an x86 prerequisite was not found (for one installed where these
#                  checks do not look). It does not override an older Fahrenheit: the mod cannot load into one.
#   -InstallPrereqs  when prerequisites are missing, install them with winget without asking: the switch is the yes (for
#                  scripted use; -InstallDotNet, its name before 0.2.0, still works). Without it the script asks first
#                  ("Install them now? [y/N]", default No), and only in an interactive console: with its input redirected
#                  or with -NonInteractive it never asks and never installs, it prints the commands instead.
#   -NonInteractive  never ask (Install.cmd -NonInteractive). Without -InstallPrereqs nothing is installed then, and without
#                  -SetFps60CfgMenuOff / -SetFps60Perf002Off fps60.ini is not changed. PowerShell's own -NonInteractive
#                  (before -File) is noticed too.
#   -SetFps60CfgMenuOff  when FFX-60fps is installed and its CFG-MENU row is on, set CFG-MENU=0 under [rows] in fps60.ini
#                  without asking: the switch is the yes (as -InstallPrereqs is for the prerequisites). Without it the script
#                  explains why and asks first ("Set CFG-MENU=0 in fps60.ini now? [y/N]", default No, or "Set CFG-MENU=0
#                  and PERF-002=0 ..." when both are on), only in an interactive console; otherwise it only prints the
#                  advice. Before the change it copies fps60.ini to fps60.ini.ffxvr-bak next to it (once: a backup already
#                  there is kept); only that one line changes or is added, every other byte of the file stays as it was.
#   -SetFps60Perf002Off  the same for FFX-60fps's PERF-002 row (0.3.0-alpha.1): PERF-002=0, which keeps FFX-60fps from
#                  stepping the frame rate down in VR. Both switches together set both lines (one backup, one write).
#
# Run with (from the ffx-vr-<version> folder, the one with README.md and tools\ in it), or double-click Install.cmd there:
#   powershell -ExecutionPolicy Bypass -File .\tools\install-mod.ps1

param([switch]$Uninstall, [switch]$Purge, [switch]$ResetLogging, [switch]$DeleteLogs, [switch]$Force, [switch]$SetFps60CfgMenuOff,
      [switch]$SetFps60Perf002Off,
      [Alias('InstallDotNet')][switch]$InstallPrereqs, [switch]$NonInteractive)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'paths.ps1')
$game  = Get-FfxvrGame
$modId = 'ffxvr'
$src   = Join-Path $FfxvrRepo "mod\$modId"
$fh    = Get-FfxvrFh $game   # FFXVR_FH_DIR, $FfxvrFhOverride (tools\paths.local.ps1), else <game>\fahrenheit; a wrong override stops here
$fhAt  = Find-FfxvrFh $game
$mods  = Join-Path $fh 'mods'
$dest  = Join-Path $mods $modId
$lo    = Join-Path $mods 'loadorder'
$loPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($lo)   # a full path, for [IO.File]
# (ffxvr.pdb from 0.2.0-alpha.1, ffxvr_native.pdb from 0.2.0-alpha.2: the debug information Fahrenheit's guides ask a mod to
# ship beside its DLLs, so a crash dump can be read. They hold no path of the PC that built them: tools\package-release.ps1
# checks.)
$files = @('ffxvr.dll', 'ffxvr.pdb', 'ffxvr.deps.json', 'ffxvr.runtimeconfig.json', 'ffxvr.manifest.json',
           'ffxvr_native.dll', 'ffxvr_native.pdb', 'openxr_loader.dll')

Write-Host "Game folder: $game"
if ($fhAt.Override) { Write-Host "Fahrenheit:  $fh (from $($fhAt.Source))" }
Write-Host ''

# Not while the game runs (its DLLs are in use), and not while Fahrenheit's mod manager is open (it would write the load
# order again from its own list at Play, and drop the line added or removed here).
Assert-FfxvrGameClosed 'the mod''s DLLs' $FfxvrModExes
if ($Purge -and -not $Uninstall) { Write-Host '-Purge goes with -Uninstall. Nothing was changed.'; exit 1 }

# The mod's logs, dumps and captures in its folder (tools\paths.ps1 $FfxvrLogPatterns), largest first.
function Get-ModLogFiles {
    if (-not (Test-Path -LiteralPath $dest)) { return @() }
    @(Get-ChildItem -LiteralPath $dest -File -ErrorAction SilentlyContinue |
      Where-Object { $n = $_.Name; [bool]($FfxvrLogPatterns | Where-Object { $n -like $_ }) } |
      Sort-Object Length -Descending)
}
function Remove-ModLogs {
    $logs = Get-ModLogFiles
    if ($logs.Count -eq 0) { Write-Host '  no old logs or captures in the mod folder'; return }
    $total = 0L
    foreach ($l in $logs) {
        try { Remove-Item -LiteralPath $l.FullName -Force -ErrorAction Stop; $total += $l.Length; Write-Host ('  deleted {0,12:N0} KB  {1}' -f ($l.Length / 1KB), $l.Name) }
        catch { Write-Host "  could not delete $($l.Name): $($_.Exception.Message)" }
    }
    Write-Host ('  freed {0:N1} MB' -f ($total / 1MB))
}

# A junction or symbolic link at or under $Dir (Windows PowerShell 5.1's Remove-Item -Recurse follows junctions into their
# targets). The walk does not descend into one.
function Find-ReparsePoint([string]$Dir) {
    $stack = New-Object System.Collections.Stack; $stack.Push((Get-Item -LiteralPath $Dir -Force))
    while ($stack.Count -gt 0) {
        $d = $stack.Pop()
        if ($d.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $d.FullName }
        foreach ($c in @(Get-ChildItem -LiteralPath $d.FullName -Force -ErrorAction SilentlyContinue)) {
            if ($c.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $c.FullName }
            if ($c.PSIsContainer) { $stack.Push($c) }
        }
    }
    return $null
}

# FMV depth (tools\paths.ps1 $FfxvrFmvDepthDir): made on this PC from the game's videos, private. Never deleted here.
# The path is normalised (Get-Item's FullName, as the FullName of the files Get-ChildItem lists) so Test-InDepth matches
# with any spelling of the game path (FFXVR_GAME_DIR with forward slashes, '..').
$destFull = if (Test-Path -LiteralPath $dest) { (Get-Item -LiteralPath $dest -Force).FullName.TrimEnd('\') } else { $dest }
$depthDir = $destFull + '\' + $FfxvrFmvDepthDir
function Get-DepthNote {
    if (-not (Test-Path -LiteralPath $depthDir)) { return $null }
    $f = @(Get-ChildItem -LiteralPath $depthDir -Recurse -File -Force -ErrorAction SilentlyContinue)
    return ('{0}\ ({1} files, {2:N1} MB: FMV depth made on this PC; delete that folder yourself if you no longer want it)' -f $FfxvrFmvDepthDir, $f.Count, (($f | Measure-Object Length -Sum).Sum / 1MB))
}
function Test-InDepth([string]$Path) { $Path.StartsWith($depthDir + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase) }

# The player's own hand packs and FMV depth in Fahrenheit's state folder (0.2.0-alpha.2; tools\paths.ps1 Get-FfxvrPlayerData):
# where they are, and that nothing here deletes them. Read-only.
function Write-PlayerDataNote {
    $pd = $null
    try { $pd = Get-FfxvrPlayerData $fh } catch { $pd = $null }
    if ($null -eq $pd -or -not $pd.StateDir) { return }
    $sp = @($pd.Packs | Where-Object { $_.Where -eq 'state' } | ForEach-Object { $_.Name })
    if ($sp.Count -eq 0 -and $pd.FvdState.Count -eq 0) { return }
    $what = @()
    if ($sp.Count -gt 0) { $what += "hands\: $($sp -join ', ')" }
    if ($pd.FvdState.Count -gt 0) { $what += ('{0}\: {1} movie(s), {2:N0} MB' -f $FfxvrFmvDepthDir, $pd.FvdState.Count, (($pd.FvdState | Measure-Object Length -Sum).Sum / 1MB)) }
    Write-Host "Your own hand packs and 3D movie data are kept in Fahrenheit's state folder: $($pd.StateDir) ($($what -join '; '))."
    Write-Host '  No tool of FFX VR deletes them. To keep a copy, copy that folder; to remove them, delete them there yourself with the game closed.'
}

# ---------------------------------------------------------------- uninstall
if ($Uninstall) {
    Assert-FfxvrWritable $mods
    if ($Purge -and (Test-Path -LiteralPath $dest)) {
        # The mod folder itself first: Windows PowerShell 5.1's Remove-Item -Recurse on a junction deletes its target's
        # contents (review B1: this check had been lost when fmvdepth\ was exempted).
        if ((Get-Item -LiteralPath $dest -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            Write-Host "  $dest is a junction or link: -Purge does not delete through it. Nothing was changed."
            Write-Host '  Remove the link yourself, or uninstall without -Purge.'
            exit 1
        }
        # Then everything in it except what is kept, which is not walked: fmvdepth\ (it may well be a junction to another
        # drive) and the player's own pack folders under hands\ (0.2.0-alpha.2: hands\ itself and the shipped packs are)
        foreach ($c in @(Get-ChildItem -LiteralPath $dest -Force | Where-Object { $_.Name -ne $FfxvrFmvDepthDir })) {
            $walk = @($c)
            if ($c.PSIsContainer -and $c.Name -eq 'hands' -and -not ($c.Attributes -band [IO.FileAttributes]::ReparsePoint)) {
                $walk = @(Get-ChildItem -LiteralPath $c.FullName -Directory -Force | Where-Object { $FfxvrHandPacks -contains $_.Name })
            }
            foreach ($w in $walk) {
                $rp = Find-ReparsePoint $w.FullName
                if ($rp) {
                    Write-Host "  $rp is a junction or link: -Purge does not delete through it. Nothing was changed."
                    Write-Host '  Remove the link yourself, or uninstall without -Purge.'
                    exit 1
                }
            }
        }
    }
    # The load-order line first: if a delete below fails part-way, Fahrenheit no longer tries to load a half-removed mod.
    # (Read and written as UTF-8 without BOM, every other mod's line kept as it is: paths.ps1 Get-FfxvrLoadOrder.)
    if (Test-Path -LiteralPath $lo) {
        $loNew = Get-FfxvrLoadOrder ([IO.File]::ReadAllLines($loPath, $FfxvrUtf8)) $modId -Remove
        if ($loNew.Changed) { [IO.File]::WriteAllLines($loPath, [string[]]$loNew.Lines, $FfxvrUtf8) }
        if ($loNew.Had) { Write-Host "  removed '$modId' from mods\loadorder" }
    }
    $ownPacks = @(Get-ChildItem -LiteralPath (Join-Path $dest 'hands') -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $FfxvrHandPacks -notcontains $_.Name })
    # (Any folder of the player's under hands\, a pack or not: it is theirs, so it is kept. The mod moves the packs into
    # Fahrenheit's state folder at its next start.)
    $ownPfx = @($ownPacks | ForEach-Object { $_.FullName.TrimEnd('\') + '\' })
    function Test-InOwnPack([string]$Path) { foreach ($q in $ownPfx) { if ($Path.StartsWith($q, [StringComparison]::OrdinalIgnoreCase)) { return $true } }; return $false }
    if ($Purge) {
        if (Test-Path -LiteralPath $dest) {
            $keepHands = $ownPacks.Count -gt 0
            $depthNote = Get-DepthNote
            # An old ffxvr.ini the mod has not moved into Fahrenheit's state folder yet is the player's settings: -Purge
            # never deletes settings, so it stays (ffxvr.ini.migrated, a copy of settings already moved, goes).
            $sfP = Get-FfxvrSettingsFile $fh
            $iniName = ''; if ($sfP.IniExists) { $iniName = Split-Path -Leaf $sfP.IniPath }
            $keepIni = ($iniName -ne '')
            # A developer's bone_labels.txt of an older build (0.2.0-alpha.2 reads it there until it saves its own copy in
            # Fahrenheit's state folder; it is never moved or deleted by the mod): theirs, so it stays too.
            $keepLabels = Test-Path -LiteralPath (Join-Path $dest 'bone_labels.txt') -PathType Leaf
            $all = @(Get-ChildItem -LiteralPath $dest -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { -not (Test-InDepth $_.FullName) -and -not (Test-InOwnPack $_.FullName) -and -not ((($keepIni -and $_.Name -eq $iniName) -or ($keepLabels -and $_.Name -eq 'bone_labels.txt')) -and [string]::Equals($_.DirectoryName.TrimEnd('\'), $destFull, [StringComparison]::OrdinalIgnoreCase)) })
            try {
                if ($depthNote -or $keepIni -or $keepHands -or $keepLabels) {
                    $keepTop = @($FfxvrFmvDepthDir)
                    if ($keepIni) { $keepTop += $iniName }
                    if ($keepLabels) { $keepTop += 'bone_labels.txt' }
                    if ($keepHands) { $keepTop += 'hands' }
                    Get-ChildItem -LiteralPath $dest -Force | Where-Object { $keepTop -notcontains $_.Name } | Remove-Item -Recurse -Force -ErrorAction Stop
                    if ($keepHands) {   # hands\ stays for the player's own folders: only the shipped packs go
                        foreach ($pk in $FfxvrHandPacks) {
                            $p = Join-Path $dest "hands\$pk"
                            if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction Stop }
                        }
                    }
                } else {
                    Remove-Item -LiteralPath $dest -Recurse -Force -ErrorAction Stop
                }
                Write-Host ('  deleted {0} ({1} files, {2:N1} MB: the mod, its logs and captures)' -f $dest, $all.Count, (($all | Measure-Object Length -Sum).Sum / 1MB))
                if ($depthNote) { Write-Host "  kept $depthNote" }
                if ($keepHands) { Write-Host ('  kept your own hand pack folders (FFX VR moves them into Fahrenheit''s state folder at its next start): ' + (($ownPacks | ForEach-Object { "hands\$($_.Name)" }) -join ', ')) }
                if ($keepLabels) { Write-Host '  kept bone_labels.txt (a developer''s bone labels from an older version; delete it yourself if you no longer want it)' }
                if ($keepIni) { Write-Host "  kept ${iniName}: settings of yours from an older version (the mod moves them into Fahrenheit's state folder at its next start, or ignores them if settings are there already)" }
            } catch {
                Write-Host "  could not delete everything in ${dest}: $($_.Exception.Message)"
                Write-Host '  Something holds a file (an Explorer window, an antivirus scan?). Close it and run -Uninstall -Purge again.'
            }
        }
    } else {
        foreach ($f in $files) {
            $p = Join-Path $dest $f
            if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Force; Write-Host "  removed $f" }
        }
        foreach ($pk in $FfxvrHandPacks) {   # the shipped hand packs; your own pack folders stay
            $p = Join-Path $dest "hands\$pk"
            if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force; Write-Host "  removed hands\$pk" }
        }
        $hd = Join-Path $dest 'hands'
        if ((Test-Path -LiteralPath $hd) -and @(Get-ChildItem -LiteralPath $hd -Force).Count -eq 0) { Remove-Item -LiteralPath $hd -Force }
        if ($ownPacks.Count -gt 0) { Write-Host ('  kept your own hand packs: ' + (($ownPacks | ForEach-Object { "hands\$($_.Name)" }) -join ', ')) }
        if ($DeleteLogs) { Remove-ModLogs }
    }
    Write-Host ''
    $depthNote = Get-DepthNote
    $left = @(if (Test-Path -LiteralPath $dest) { Get-ChildItem -LiteralPath $dest -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { -not (Test-InDepth $_.FullName) } })
    if ($left.Count -eq 0 -and -not $depthNote) {
        if (Test-Path -LiteralPath $dest) { Remove-Item -LiteralPath $dest -Force -Recurse -ErrorAction SilentlyContinue }
        Write-Host "Done. Nothing of FFX VR is left in $mods."
    } elseif ($left.Count -eq 0) {
        Write-Host "Done. Left in ${dest}: $depthNote"
    } else {
        Write-Host ('Done. Left in {0} ({1} files, {2:N1} MB): files of yours (own hand packs not moved yet, old settings, logs, captures):' -f $dest, $left.Count, (($left | Measure-Object Length -Sum).Sum / 1MB))
        $left | Sort-Object Length -Descending | Select-Object -First 8 | ForEach-Object { Write-Host ('  {0,12:N0} KB  {1}' -f ($_.Length / 1KB), $_.Name) }
        if (-not $Purge) { Write-Host '  To remove them too: install-mod.ps1 -Uninstall -Purge' }
        if ($depthNote) { Write-Host "  Also kept: $depthNote" }
    }
    # The settings are in Fahrenheit's state folder since 0.2.0-alpha.1, not in the mod folder: never deleted here.
    $sfU = Get-FfxvrSettingsFile $fh
    if ($sfU.Kind -eq 'ini') {
        Write-Host "Your settings are kept: still in the old $($sfU.IniPath) (a reinstall moves them into Fahrenheit's state folder at the next start)"
    } elseif ($sfU.StateExists) {
        Write-Host "Your settings are kept in Fahrenheit's state folder: $($sfU.StatePath)"
        Write-Host '  (a reinstall finds them there; to start from the defaults instead, delete or rename that file with the game closed)'
    }
    Write-PlayerDataNote
    exit 0
}

# ---------------------------------------------------------------- checks
$problems = 0
Write-Host '[checks]'

# Fahrenheit: there (bin\fhstage0.exe and fhstage1.dll), and 1.0.x or 1.1.x (paths.ps1 Get-FfxvrFhVerdict; 1.1.0, the
# recommended one, since 0.3.0-alpha.1). An alpha (FFX VR up to 0.1.0-alpha.2 ran on 1.0.0-alpha12) stops the install with
# the update steps; a 1.0.x installs, with a note that 1.1.0 is recommended and the same steps (optional). This script
# never deletes or replaces Fahrenheit's files itself.
$fhOk = (Test-FfxvrFh $fh) -and (Test-Path -LiteralPath (Join-Path $fh 'bin\fhstage1.dll'))
$fhOld = $false
if ($fhOk) {
    Write-Host "  Fahrenheit         : found ($fh)"
    $i = Get-FfxvrFhInfo (Join-Path $fh 'bin')
    if ($i -and $i.Verdict -eq 'old') {
        $fhOld = $true
        Write-Host "  Fahrenheit version : $($i.Text) - too old: this FFX VR needs Fahrenheit $FfxvrFhSeries ($FfxvrFhVersion recommended)."
        Write-Host '                       To update it (your saves, settings and mods are kept):'
        foreach ($l in @(Get-FfxvrFhUpdateSteps $fh)) { Write-Host "                         $l" }
        $problems++
    } elseif ($i) {
        $note = ''
        if ($i.Verdict -eq 'supported') { $note = " (a $FfxvrFhSeries build; FFX VR is tested with release v$FfxvrFhVersion)" }
        elseif ($i.Verdict -ne 'tested') { $note = " (untested: FFX VR is tested with release v$FfxvrFhVersion)" }
        Write-Host "  Fahrenheit version : $($i.Text)$note"
        $fhRec = $FfxvrFhVersion -replace '\.\d+$', ''
        if (($i.Verdict -eq 'tested' -or $i.Verdict -eq 'supported') -and -not $i.Version.StartsWith("$fhRec.")) {
            Write-Host "                       It works. Fahrenheit $FfxvrFhVersion is recommended (optional). To update it later (your"
            Write-Host '                       saves, settings and mods are kept):'
            foreach ($l in @(Get-FfxvrFhUpdateSteps $fh)) { Write-Host "                         $l" }
        }
    } else {
        Write-Host "  Fahrenheit version : not readable (no fh.dll in $fh\bin): extract the whole $FfxvrFhZip again."
    }
} else {
    Write-Host "  Fahrenheit         : NOT FOUND (expected $fh\bin\fhstage0.exe)"
    Write-Host "                       FFX VR is a Fahrenheit mod. Download $FfxvrFhZip from"
    Write-Host "                       $FfxvrFhUrl (under Assets)"
    Write-Host "                       and extract it into $fh\ so that its bin folder becomes $fh\bin (README.md, section 2)."
    Write-Host '                       Fahrenheit kept in another folder? Name it with FFXVR_FH_DIR or in tools\paths.local.ps1'
    Write-Host '                       (README.md, section 2, "Fahrenheit in another folder").'
    $problems++
}

# What Fahrenheit 1.0 needs installed (paths.ps1 Get-FfxvrPrereqs): the .NET 11 runtime and the Visual C++ Redistributable,
# each in x86 and x64. Found, or offered for install with winget: ONE prompt lists everything that is missing or too old.
# Nothing is installed without a yes: the callout says what, from where and how, then "Install them now? [y/N]" (default
# No), asked only in an interactive console; -InstallPrereqs is the yes up front; with the input redirected, with
# -NonInteractive (this script's switch or PowerShell's own) or in a host with no console, it never asks and never
# installs (it prints the commands instead). winget runs Microsoft's installers (Windows' own UAC prompt, if any); this
# script asks for no elevation itself. winget's own output is shown (piped to the console: inside this function it would
# otherwise become the function's return value and never be printed). A winget that cannot be started, ends with an error
# code or leaves a part missing never ends the script: the part is looked for again afterwards, and one line names its
# download page. A part whose state could not be checked at all ('unknown') is never offered: only named, with its page.
$WingetAccept = @('--accept-package-agreements', '--accept-source-agreements')
# Asking is possible only in an interactive console: not with -NonInteractive (this script's switch), not with the input
# redirected, not under PowerShell's own -NonInteractive (Read-Host throws there; any abbreviation, -noni ...), not in a
# host with no console (remoting, a runspace's default host).
function Test-InstallConsole {
    try {
        if ($NonInteractive) { return $false }
        if (-not [Environment]::UserInteractive -or [Console]::IsInputRedirected) { return $false }
        if (@([Environment]::GetCommandLineArgs() | Where-Object { "$_" -match '^[-/]noni' }).Count -gt 0) { return $false }
        if ($Host.Name -eq 'ServerRemoteHost' -or $Host.Name -eq 'Default Host') { return $false }
        return $true
    } catch { return $false }
}
function Write-PrereqLines($List, [string]$After = '') {
    foreach ($q in @($List)) {
        $t = $q.Found
        if ($q.State -ne 'ok' -and $After) { $t = "still $t $After" } elseif ($After) { $t = "$t (installed just now)" }
        if ($q.State -ne 'ok' -and -not $q.Required) { $t += " - only Fahrenheit's own launcher and mod manager need it" }
        Write-Host ('  {0,-19}: {1}' -f $q.Short, $t)
    }
}
$script:WingetRc = @{}    # each package's winget exit code, once it ran (by Key; $null: it gave none)
$script:WingetErr = @{}   # each package's error text when the winget call itself stopped with an error (by Key)
# $Missing: the prerequisites to offer. True when winget ran (the caller looks again); false when nothing was installed (the
# reason printed).
function Request-PrereqInstall($Missing) {
    Write-Host ''
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Host '  winget (the Windows package manager) is not available on this PC (an older Windows 10 without App Installer),'
        Write-Host '  so nothing can be installed from here. Download what is missing yourself:'
        foreach ($q in @($Missing)) { Write-Host "    $($q.Name): $($q.Url)  : $($q.Pick)" }
        return $false
    }
    Write-Host '  ----------------------------------------------------------------------------------------------------------'
    Write-Host '  Fahrenheit needs the following, and it is missing or too old on this PC. It can be installed now:'
    foreach ($q in @($Missing)) {
        $why = 'only Fahrenheit''s own launcher and mod manager need the x64 one; Play.cmd works without it'
        if ($q.Required) { $why = 'needed: the game is 32-bit, so Fahrenheit and its mods (FFX VR too) load through the x86 one' }
        Write-Host "    What:   Microsoft $($q.Name)"
        Write-Host "            ($why)"
        Write-Host ('    How:    winget ' + ((@($q.Winget) + $WingetAccept) -join ' '))
    }
    Write-Host '    From:   Microsoft, through winget, the Windows package manager'
    Write-Host '            (the two --accept switches accept each package''s licence and winget''s source terms for you, only'
    Write-Host '            because you say yes here)'
    Write-Host '    Size:   each is a download of about 15 to 30 MB; a minute or two each'
    Write-Host '    Windows may ask for permission (a UAC prompt) for each: that is Microsoft''s installer.'
    Write-Host '  ----------------------------------------------------------------------------------------------------------'
    if ($InstallPrereqs) { Write-Host '  -InstallPrereqs: yes, installing.' }
    elseif (-not (Test-InstallConsole)) {
        Write-Host '  No console to ask in (the input is redirected, or PowerShell runs -NonInteractive): nothing is installed. Run the'
        Write-Host '  commands above yourself (without the --accept switches they ask you), or pass -InstallPrereqs.'
        return $false
    } else {
        $a = ''
        $ask = if (@($Missing).Count -eq 1) { '  Install it now? [y/N]' } else { '  Install them now? [y/N]' }
        try { $a = Read-Host $ask } catch { $a = '' }   # (a host that cannot ask: No)
        if ("$a".Trim() -notmatch '^(?i)(y|yes)$') { Write-Host '  Not installed (you said no).'; return $false }
    }
    foreach ($q in @($Missing)) {
        Write-Host ''
        Write-Host "  Running winget for $($q.Name) (its own messages follow):"
        $wa = @($q.Winget) + $WingetAccept
        $wrc = $null; $werr = ''
        $global:LASTEXITCODE = $null
        # winget writes UTF-8, and Windows PowerShell reads a piped program's output with the console's output encoding (the
        # OEM code page: winget's progress bars would come out garbled): UTF-8 for the call, the old one put back after.
        $enc = $null
        try { $enc = [Console]::OutputEncoding; [Console]::OutputEncoding = $FfxvrUtf8 } catch { $enc = $null }
        # In a try: under ErrorActionPreference Stop a winget that is found but cannot be started (a broken App Installer, an
        # alias stub) would end the whole script. (stderr goes to the console by itself; no 2>&1: under Stop, PS 5.1 would
        # throw on its first line.)
        try {
            & winget @wa | Out-Host
            $wrc = $LASTEXITCODE
        } catch { $werr = "$($_.Exception.Message)".Trim() } finally { if ($null -ne $enc) { try { [Console]::OutputEncoding = $enc } catch { } } }
        $script:WingetRc[$q.Key] = $wrc
        $script:WingetErr[$q.Key] = $werr
        Write-Host ''
        if ($werr) { Write-Host "  winget stopped with an error: $werr" }   # (it could not be started, or the call failed part-way)
        elseif ($null -eq $wrc) { Write-Host '  winget finished (no exit code).' }
        elseif ($wrc -eq 0) { Write-Host '  winget finished (exit code 0: success).' }
        else { Write-Host ('  winget finished with exit code {0} (0x{1:X8}; look that number up if its message above is unclear).' -f $wrc, ([int]$wrc)) }
    }
    return $true
}
$pre = @(Get-FfxvrPrereqs)   # (paths.ps1; check-setup.ps1 looks the same way; the x86 one of each pair first)
Write-PrereqLines $pre
# What can be offered: missing, or (Visual C++) too old. Not 'unknown' (nowhere to look for .NET on this PC): that one is
# only named, with its page.
foreach ($q in @($pre | Where-Object { $_.State -eq 'unknown' })) {
    Write-Host "                       $($q.Short) could not be checked on this PC, so it is not offered here. If it is missing, get it from: $($q.Url)  : $($q.Pick)"
}
$missing = @($pre | Where-Object { $_.State -eq 'missing' -or $_.State -eq 'old' })
if ($missing.Count -gt 0) {
    if (@($missing | Where-Object { $_.Key -like 'dotnet-*' }).Count -gt 0) {
        Write-Host '                       (.NET: looked in Program Files\dotnet, Program Files (x86)\dotnet, the DOTNET_ROOT variables and the registered locations)'
    }
    if (Request-PrereqInstall $missing) {
        $was = @($missing | ForEach-Object { $_.Key })
        $pre = @(Get-FfxvrPrereqs)
        Write-Host ''
        Write-PrereqLines @($pre | Where-Object { $was -contains $_.Key }) 'after winget'
        # One line for each part that winget did not bring, or brought with an error: what happened, and its own download
        # page. (winget matches installed apps by their Apps & Features entries: with the x64 .NET runtime or the SDK
        # installed it may take that for the x86 runtime and install nothing, "no applicable upgrade"; or its package may
        # be older than what is needed.)
        foreach ($q in @($pre | Where-Object { $was -contains $_.Key })) {
            $rc = $script:WingetRc[$q.Key]; $err = $script:WingetErr[$q.Key]
            $manual = "$($q.Url)  : $($q.Pick)"
            if ($q.State -ne 'ok') {
                $why = "winget ended with exit code $rc"
                if ($err) { $why = 'winget stopped with an error' }
                elseif ($null -eq $rc) { $why = 'winget gave no exit code' }
                elseif ($rc -eq 0) { $why = 'winget reported success, but it is still not there (winget may have taken the other architecture''s package or the SDK for it, or its package is older than what is needed)' }
                Write-Host "  $($q.Short): NOT installed: $why. Download it yourself and run it: $manual"
            } elseif ($err -or ($null -ne $rc -and $rc -ne 0)) {
                Write-Host "  $($q.Short): it is there now, although winget ended with an error. If Fahrenheit does not start, install it again from: $manual"
            }
        }
    }
}
$blockers = @($pre | Where-Object { $_.Required -and $_.State -ne 'ok' })
$problems += $blockers.Count

$rt32 = (Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Khronos\OpenXR\1' -Name ActiveRuntime -ErrorAction SilentlyContinue).ActiveRuntime
if (-not $rt32) {
    Write-Host '  OpenXR (32-bit)    : none registered. In the Virtual Desktop Streamer, choose VDXR as the OpenXR runtime.'
    $problems++
} elseif ($rt32 -match 'virtualdesktop') {
    Write-Host "  OpenXR (32-bit)    : VDXR ($rt32)"
} else {
    Write-Host "  OpenXR (32-bit)    : $rt32"
    Write-Host '                       Not VDXR. Only Virtual Desktop (VDXR) has been tested; choose it in the Streamer.'
}

# fps60_ffx.dll, not dbghelp.dll: another mod (or Fahrenheit's own fix-up) may also use that name.
if (Test-Path -LiteralPath (Join-Path $game 'fps60_ffx.dll')) {
    Write-Host '  FFX-60fps          : looks installed (fps60_ffx.dll next to FFX.exe)'
} else {
    Write-Host '  FFX-60fps          : not installed (recommended; see README.md)'
}
Write-Host ''

# 0.1.0-alpha.2 (GitHub #3): without Fahrenheit or an x86 prerequisite the mod cannot load, so nothing is installed until
# they are there (the fix is printed above; -Force installs anyway: the checks may not see one installed elsewhere).
# 0.2.0: a Fahrenheit older than 1.0.0 always stops the install, -Force or not: its version was read from its fh.dll, and
# this mod (built against Fahrenheit 1.0.0 and .NET 11) cannot load into it. The -Force hint is not printed then.
if ($fhOld -or ((-not $fhOk -or $blockers.Count -gt 0) -and -not $Force)) {
    if (-not $fhOk) { Write-Host "Not installed: Fahrenheit ($FfxvrFhVersion recommended) has to be in place first (above; README.md, section 2)." }
    if ($fhOld) { Write-Host "Not installed: Fahrenheit has to be updated to $FfxvrFhVersion first (the steps are above; README.md, section 2)." }
    foreach ($q in $blockers) {
        $what = 'is missing'
        if ($q.State -eq 'old') { $what = 'is too old' } elseif ($q.State -eq 'unknown') { $what = 'could not be checked' }
        Write-Host "Not installed: the $($q.Name) $what. Install it (in a terminal:"
        Write-Host ('  winget ' + (@($q.Winget) -join ' '))
        Write-Host "  or from $($q.Url) : $($q.Pick)), then run this again (Install.cmd offers to install it for you)."
    }
    if ($fhOld) {
        if ($Force) { Write-Host '-Force does not change that: this FFX VR cannot load into an older Fahrenheit.' }
    } else {
        Write-Host 'If you are sure it is there (installed somewhere this check does not look), install anyway: open a terminal in'
        Write-Host 'this folder and run (a double-click cannot pass the switch):'
        Write-Host '  .\Install.cmd -Force'
    }
    Write-Host 'Check setup.cmd lists everything else.'
    exit 1
}

# ---------------------------------------------------------------- copy
foreach ($f in $files) {
    if (-not (Test-Path -LiteralPath (Join-Path $src $f))) {
        Write-Host "ERROR: $f is missing from $src. Extract the whole zip again."
        exit 1
    }
}
Assert-FfxvrWritable $mods
Write-Host "[install] -> $dest"
New-Item -ItemType Directory -Force -Path $dest | Out-Null
foreach ($f in $files) {
    Copy-Item -LiteralPath (Join-Path $src $f) -Destination $dest -Force
    $p = Join-Path $dest $f
    Unblock-File -LiteralPath $p -ErrorAction SilentlyContinue   # drop the "downloaded from the internet" mark
    Write-Host ('  {0}  ({1} bytes)' -f $f, (Get-Item -LiteralPath $p).Length)
}
# VR hands: the shipped hand packs (replaced); a pack folder of your own under hands\ is left as it is.
foreach ($pk in $FfxvrHandPacks) {
    $from = Join-Path $src "hands\$pk"
    if (-not (Test-Path -LiteralPath (Join-Path $from 'right.glb'))) { Write-Host "  WARNING: hands\$pk is missing from the zip: VR hands will draw boxes. Extract the whole zip again."; continue }
    $to = Join-Path $dest "hands\$pk"
    New-Item -ItemType Directory -Force -Path $to | Out-Null
    foreach ($f in @(Get-ChildItem -LiteralPath $from -File)) {
        Copy-Item -LiteralPath $f.FullName -Destination $to -Force
        Unblock-File -LiteralPath (Join-Path $to $f.Name) -ErrorAction SilentlyContinue
    }
    Write-Host "  hands\$pk\  (the generic hand)"
}
# The optional target art (its own zip, extracted over this one): the Bushido targets (art\targets) and the overdrive bar
# (art\odbar, Tidus's Swordplay bar and Lulu's countdown); each copied when present, its files replaced; nothing is deleted.
foreach ($art in @(@('targets', 'the Bushido targets', 'the mod draws plain targets'), @('odbar', 'the overdrive bar', 'the mod draws its plain overdrive bar'))) {
    $artFrom = Join-Path $src ('art\' + $art[0])
    $artTo = Join-Path $dest ('art\' + $art[0])
    if (Test-Path -LiteralPath $artFrom) {
        New-Item -ItemType Directory -Force -Path $artTo | Out-Null
        $artN = 0
        foreach ($f in @(Get-ChildItem -LiteralPath $artFrom -File)) {
            Copy-Item -LiteralPath $f.FullName -Destination $artTo -Force
            Unblock-File -LiteralPath (Join-Path $artTo $f.Name) -ErrorAction SilentlyContinue
            $artN++
        }
        Write-Host ('  art\{0}\  ({1} files: the optional target art, {2})' -f $art[0], $artN, $art[1])
    } elseif (Test-Path -LiteralPath $artTo) {
        Write-Host ('  art\{0}\  (kept: the target art installed before, {1}; none in this folder)' -f $art[0], $art[1])
    } else {
        Write-Host ('  art\{0}\  (the optional target art, {1}: not found, looked in {2}; {3})' -f $art[0], $art[1], $artFrom, $art[2])
    }
}

# ---------------------------------------------------------------- loadorder
# One mod id a line. Fahrenheit 1.0's zip brings no mods\loadorder: it is made here then. (Fahrenheit's mod manager writes
# the same file when Play is pressed in it; a mod in mods\ that is in this file shows as enabled there.)
# Fahrenheit reads it with File.ReadAllLines and does not trim a line, so (paths.ps1 Get-FfxvrLoadOrder): the file is read
# and written as UTF-8 without BOM (another mod's id may not be ASCII); a line that is 'ffxvr' with spaces around it or in
# other letter case counts as ours, so no second line is added, and it is written back as exactly 'ffxvr'; blank lines go.
$loNow = @()
if (Test-Path -LiteralPath $lo) { $loNow = [IO.File]::ReadAllLines($loPath, $FfxvrUtf8) }
$loNew = Get-FfxvrLoadOrder $loNow $modId
if ($loNew.Changed) { [IO.File]::WriteAllLines($loPath, [string[]]$loNew.Lines, $FfxvrUtf8) }
if (-not $loNew.Had) { Write-Host "  added '$modId' to mods\loadorder" }
elseif ($loNew.Changed) { Write-Host "  '$modId' already in mods\loadorder (the file was tidied: its '$modId' line is exactly that now, once, and blank lines are gone)" }
else { Write-Host "  '$modId' already in mods\loadorder" }

# ---------------------------------------------------------------- logging
# A fresh install has no settings: the mod's defaults have every diagnostic off. Settings kept from an earlier (tester or
# developer) install may still have them on; -ResetLogging turns them off. Where they are: paths.ps1 Get-FfxvrSettingsFile
# (Fahrenheit's global state file, or an old ffxvr.ini not moved yet). Nothing here creates or overwrites them.
Write-Host ''
Write-Host '[settings and logging]'
$sf = Get-FfxvrSettingsFile $fh
$sfText = ''
if ($sf.Error) { Write-Host "  The settings could not be read: $($sf.Error). They are left as they are." }
elseif ($sf.Kind -eq 'state') { Write-Host "  your settings are kept, in Fahrenheit's global state: $($sf.StatePath)"; $sfText = $sf.Text }
elseif ($sf.Kind -eq 'ini') {
    Write-Host "  your settings are kept: still in the old $($sf.IniPath); at its next start FFX VR moves them into"
    Write-Host "  Fahrenheit's global state ($($sf.StatePath)) and renames the old file to ffxvr.ini.migrated"
    $sfText = $sf.Text
}
elseif ($sf.Kind -eq 'damaged') { Write-Host "  $($sf.StatePath) looks damaged: at its next start FFX VR keeps it as a .bad copy and uses the defaults" }
else { Write-Host "  no settings yet: the defaults (diagnostics all off); FFX VR keeps them in $($sf.StatePath) from the first change" }
if ($sfText -and $ResetLogging) {
    & (Join-Path $PSScriptRoot 'set-logging.ps1') -Profile Release -IniPath $sf.Path
} elseif ($sfText) {
    $on = Get-FfxvrDiagOn $sfText
    if ($on.Count -gt 0) {
        Write-Host ('  WARNING: your settings have diagnostics on: ' + ($on -join ', '))
        Write-Host '           They write large logs and cost frame time. Turn them off with:'
        Write-Host '             powershell -ExecutionPolicy Bypass -File .\tools\install-mod.ps1 -ResetLogging'
    } else { Write-Host '  diagnostics: all off' }
}
Write-Host '  Change settings in F8 in the game. To start again from the defaults: with the game closed, delete or rename that file.' 
Write-PlayerDataNote
if ($DeleteLogs) { Remove-ModLogs }
else {
    $logs = Get-ModLogFiles; $sz = ($logs | Measure-Object Length -Sum).Sum
    if ($sz -gt 50MB) { Write-Host ('  {0:N0} MB of old logs and captures in the mod folder; -DeleteLogs removes them' -f ($sz / 1MB)) }
}

# ---------------------------------------------------------------- settings kept from an older build
# Kept settings hold every key, so a default that changed does not reach them. 0.1.0-alpha.1: VR hands are on by default
# (vr_hands, 0 before). Nothing is changed here: the note only says what the player has and where the switch is.
if ($sfText -and ((Get-FfxvrSettingsPart $sfText).Text -match '(?m)^\s*vr_hands\s*=\s*0\s*$')) {
    Write-Host ''
    Write-Host '[settings kept from an older version]'
    Write-Host '  Your kept settings have VR hands off (vr_hands=0, the default before 0.1.0-alpha.1). A fresh install has them on.'
    Write-Host '  To turn them on: F8 > Hands > "VR hands: your own hands at the controllers".'
    Write-Host '  The cloister sphere grab and tap to press need them.'
}

# ---------------------------------------------------------------- FFX-60fps's CFG-MENU and PERF-002 (fps60.ini in the game folder)
# Two of FFX-60fps's rows, both on by default, are wanted off (tools\paths.ps1, above Get-FfxvrFps60Row):
# - CFG-MENU: its own rows in the game's Config page start too early under Fahrenheit, and the game closes at startup.
# - PERF-002 (0.3.0-alpha.1): it steps the frame rate down when it thinks the PC cannot keep up; in VR it takes the
#   headset's pacing for a slow PC and holds a lower rate (60 at fps=90) through battles.
# fps60.ini is FFX-60fps's file, so it is changed only on a yes: one "y" at one prompt for the rows that are on (asked only
# in an interactive console, Test-InstallConsole), or a switch, the yes up front for its own row (-SetFps60CfgMenuOff,
# -SetFps60Perf002Off). Without a console to ask in (-NonInteractive) nothing changes for a row without its switch: the
# advice is printed. Before the change, fps60.ini.ffxvr-bak is made next to it, once (one already there is never
# overwritten), and if that copy fails nothing is changed; then only those lines change or are added (Set-FfxvrFps60RowOff,
# one row after the other on the text), the rest written back byte for byte (ISO-8859-1 both ways), in one write. Not
# while the game or its launcher runs (checked again just before the write: the prompt may have waited); never a UTF-16
# file (only advice then). A failure in this part never fails the install: the mod is installed by now, and the setup
# check below still runs.
try {
    if (Test-Path -LiteralPath (Join-Path $game 'fps60_ffx.dll')) {
        $f60File = Join-Path $game 'fps60.ini'
        $f60Bak = $f60File + '.ffxvr-bak'
        $f60Full = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($f60File)   # a full path, for [IO.File]
        $f60Have = Test-Path -LiteralPath $f60File
        $f60 = [pscustomobject]@{ Text = ''; Utf16 = $false; Error = '' }   # no fps60.ini: FFX-60fps's defaults, both rows on
        if ($f60Have) { $f60 = Read-FfxvrFps60Ini $f60Full }
        if ($null -eq $f60.Text) {
            Write-Host ''
            Write-Host "  fps60.ini could not be read ($($f60.Error)); CFG-MENU and PERF-002 not checked. Check setup.cmd looks again."
        } else {
            # The rows that are not off, each with why it counts as on.
            $f60Rows = @()
            foreach ($f60Name in @('CFG-MENU', 'PERF-002')) {
                $f60r = Get-FfxvrFps60Row $f60.Text $f60Name
                if ($f60r.State -eq 'off') { continue }
                $f60Why = "fps60.ini has no $f60Name line in its first [rows] section, and on is FFX-60fps's default"
                if (-not $f60r.Rows) { $f60Why = "fps60.ini has no [rows] section that FFX-60fps reads, and on is its default" }
                if (-not $f60Have) { $f60Why = "there is no fps60.ini, and on is FFX-60fps's default" }
                elseif ($f60r.State -eq 'on') { $f60Why = "$f60Name=$($f60r.Value) in the first [rows] section of fps60.ini" }
                elseif ($f60r.Found) { $f60Why = "$f60Name=$($f60r.Value) is not a number, so FFX-60fps uses its default, on" }
                $f60Rows += [pscustomobject]@{ Name = $f60Name; Why = $f60Why }
            }
            if ($f60Rows.Count -gt 0) {
                $f60All = (@($f60Rows | ForEach-Object { $_.Name + '=0' })) -join ' and '
                Write-Host ''
                Write-Host "[FFX-60fps: $((@($f60Rows | ForEach-Object { $_.Name })) -join ' and ')]"
                Write-Host '  ----------------------------------------------------------------------------------------------------------'
                foreach ($x in $f60Rows) {
                    if ($x.Name -eq 'CFG-MENU') {
                        Write-Host "  FFX-60fps is installed, and its CFG-MENU row is on ($($x.Why))."
                        Write-Host '  That row adds FFX-60fps''s own rows to the game''s Config page. Under Fahrenheit those rows start too early'
                        Write-Host '  (before the game itself has started), and the game closes at startup. CFG-MENU=0 avoids that.'
                        Write-Host '  What you lose: FFX-60fps''s rows in the game''s Config page. Its settings stay in fps60.ini (edit them there).'
                    } else {
                        Write-Host "  FFX-60fps is installed, and its PERF-002 row is on ($($x.Why))."
                        Write-Host '  That row steps the frame rate down (90 to 60 fps) when FFX-60fps thinks the PC cannot keep up. In VR it takes'
                        Write-Host '  the headset''s frame pacing for a slow PC and holds the lower rate, mostly in battles. PERF-002=0 keeps the'
                        Write-Host '  fps= rate of fps60.ini (if the PC really cannot hold it, set a lower fps= there).'
                    }
                }
                Write-Host "    File:   $f60File"
                if ($f60Have) {
                    Write-Host "    Change: $f60All under the first [rows] (added if not there, and a [rows] line at the"
                    Write-Host '            end if FFX-60fps would find none); every other line stays as it is'
                    Write-Host "    Backup: $f60Bak, made before the change (once; to undo, copy it back over fps60.ini)"
                } else {
                    Write-Host "    Change: a new fps60.ini with only [rows] and $f60All (FFX-60fps uses its defaults for the rest)"
                }
                Write-Host '  ----------------------------------------------------------------------------------------------------------'
                # The rows to set: a switch is the yes for its own row; the others are asked about together, in a console only.
                $f60Switch = @{ 'CFG-MENU' = '-SetFps60CfgMenuOff'; 'PERF-002' = '-SetFps60Perf002Off' }
                $f60Set = @()
                $f60Ask = @()
                foreach ($x in $f60Rows) {
                    if (($x.Name -eq 'CFG-MENU' -and $SetFps60CfgMenuOff) -or ($x.Name -eq 'PERF-002' -and $SetFps60Perf002Off)) { $f60Set += $x.Name }
                    else { $f60Ask += $x.Name }
                }
                if ($f60.Utf16) {
                    Write-Host "  fps60.ini is UTF-16, which this script does not edit: add $f60All under [rows] yourself (Notepad)."
                    $f60Set = @()
                } else {
                    if ($f60Set.Count -gt 0) { Write-Host ('  ' + ((@($f60Set | ForEach-Object { $f60Switch[$_] })) -join ', ') + ': yes, setting it.') }
                    if ($f60Ask.Count -gt 0) {
                        $f60AskAll = (@($f60Ask | ForEach-Object { $_ + '=0' })) -join ' and '
                        if (-not (Test-InstallConsole)) {
                            $f60Sw = (@($f60Ask | ForEach-Object { $f60Switch[$_] })) -join ' '
                            Write-Host "  No console to ask in (the input is redirected, or PowerShell runs -NonInteractive): $f60AskAll not set."
                            Write-Host "  Add $f60AskAll under [rows] in fps60.ini yourself, or run this again with $f60Sw."
                        } else {
                            $a = ''
                            try { $a = Read-Host "  Set $f60AskAll in fps60.ini now? [y/N]" } catch { $a = '' }   # (a host that cannot ask: No)
                            if ("$a".Trim() -match '^(?i)(y|yes)$') { $f60Set += $f60Ask }
                            else { Write-Host "  $f60AskAll not set in fps60.ini (you said no). Check setup.cmd will warn about it; Install.cmd asks again." }
                        }
                    }
                }
                $f60Yes = ($f60Set.Count -gt 0)
                if ($f60Yes -and (Get-FfxvrGameProcess $FfxvrRootExes).Count -gt 0) {
                    Write-Host '  The game or its launcher is running now: fps60.ini not changed. Close it and run Install.cmd again.'
                    $f60Yes = $false
                }
                if ($f60Yes) {
                    $f60Text = $f60.Text
                    $f60SetAll = (@($f60Set | ForEach-Object { $_ + '=0' })) -join ' and '
                    $f60Done = @()
                    foreach ($f60Name in $f60Set) {
                        $f60New = Set-FfxvrFps60RowOff $f60Text $f60Name   # (paths.ps1: changes or adds that one line; the rest stays byte for byte)
                        $f60Text = $f60New.Text
                        if ($f60New.How -eq 'changed') { $f60Done += "its $f60Name line is now $f60Name=0" }
                        elseif ($f60New.How -eq 'added') { $f60Done += "$f60Name=0 added under [rows]" }
                        elseif ($f60New.How -eq 'section') { $f60Done += "[rows] with $f60Name=0 added at the end" }
                    }
                    $f60Ok = $true
                    if ($f60Have -and -not (Test-Path -LiteralPath $f60Bak)) {
                        try { Copy-Item -LiteralPath $f60File -Destination $f60Bak -ErrorAction Stop; Write-Host "  backed up fps60.ini to $f60Bak" }
                        catch { $f60Ok = $false; Write-Host "  could not back up fps60.ini ($($_.Exception.Message)): it is not changed." }
                    } elseif ($f60Have) { Write-Host "  kept the backup already there: $f60Bak" }
                    if ($f60Ok) {
                        try {
                            [IO.File]::WriteAllBytes($f60Full, [Text.Encoding]::GetEncoding(28591).GetBytes($f60Text))
                            if ($f60Have) { Write-Host "  fps60.ini: $($f60Done -join '; ')" }
                            else { Write-Host "  fps60.ini: made, with [rows] and $f60SetAll" }
                        } catch {
                            Write-Host "  could not write fps60.ini ($($_.Exception.Message))."
                            if ($f60Have) { Write-Host "  If it is damaged now, copy $f60Bak back over it." }
                        }
                    }
                }
            }
        }
    }
} catch { Write-Host ''; Write-Host "  FFX-60fps's CFG-MENU and PERF-002 were not checked ($($_.Exception.Message)). Check setup.cmd checks them." }

# ---------------------------------------------------------------- the setup check (Check setup.cmd), on what is now installed
# A failure of the checker itself never fails the install. Its exit code is its number of FAIL lines.
$cs = Join-Path $PSScriptRoot 'check-setup.ps1'
if (Test-Path -LiteralPath $cs) {
    Write-Host ''
    try { & $cs -FromInstaller; $problems = [int]$LASTEXITCODE }   # it rechecks everything above, on the installed mod
    catch { Write-Host "  (the setup check could not run: $($_.Exception.Message))" }
}

Write-Host ''
if ($problems -gt 0) {
    Write-Host "Installed, but $problems check(s) above say FAIL: fix the FAIL lines first (Check setup.cmd shows the list again)."
} else {
    Write-Host 'Installed. Start the game: double-click Play.cmd, or:  powershell -ExecutionPolicy Bypass -File .\tools\run-ffx.ps1'
}
if (Test-Path -LiteralPath (Join-Path $FfxvrRepo 'TESTING.md')) {
    Write-Host 'Testing this build? TESTING.md (next to README.md) says what to try and what to send back.'
}
# The mod is installed: exit code 0, whatever the setup check's own count was (Install.cmd passes the code on; 1 above is
# "not installed").
exit 0
