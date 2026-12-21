# run-ffx.ps1
#
# Launches Final Fantasy X through the Fahrenheit loader and captures all output
# into logs\ in this repository, plus any log files the game or Fahrenheit write
# during the run, and a copy of the mod's settings (Fahrenheit's global state file for the mod; before the mod's first
# start after 0.2.0-alpha.1, the old ffxvr.ini: tools\paths.ps1 Get-FfxvrSettingsFile).
#
# Fahrenheit is found by tools\paths.ps1 (Get-FfxvrFh: <game>\fahrenheit, or the folder FFXVR_FH_DIR / $FfxvrFhOverride
# names) and started as  fhstage0.exe "<full path to FFX.exe>", so it works wherever Fahrenheit is.
#
# Session logs (0.2.0-alpha.1): Fahrenheit 1.0 writes each game session's logs into a folder of its own,
# <fahrenheit>\logs\<yyyyMMdd_HHmmss>\ (core.log, one log per module: ours is FFXVR.FFXVRModule.log), and FFX VR now writes
# its own logs there too (ffxvr_diag.log, ffxvr_native.log, ...). After the run this finds that folder (tools\paths.ps1
# Get-FfxvrLogSession: the newest one with FFX VR's module log that started during this run), names it and zips it into
# logs\run-<date>-<time>-fahrenheit-logs-<session>.zip: what Fahrenheit's guide asks for with a bug report.
#
# Crash logs: Fahrenheit 1.0's stage 0 writes <fahrenheit>\crash\<time>.log and .dmp when the game crashes, and also for an
# access violation or C++ exception that the game or a driver went on to handle (so one can appear without a crash; the
# game may look frozen for 20 to 60 seconds while it is written). This run's .log files are copied next to the other
# logs; the .dmp files never are (they are large and hold much more of the PC's memory). Both name Windows user folders.
#
# Steam must already be running. Do NOT run this elevated - Fahrenheit's docs
# say running it as administrator breaks startup.
#
# -Desktop 2560x1440 (optional; default off): the primary display's desktop at that size while the game runs, for the
# game at 2560x1440 on a 4K monitor (game-settings.ps1: the game crashed at startup when its size was not the desktop's).
# The display must list the size (an NVIDIA custom resolution, say; tools\desktop-res.ps1 lists what it offers). The mode
# is temporary (desktop-res.ps1): nothing is saved, it is put back when the game has closed (or on Ctrl+C, from the switch
# on), and Windows puts it back by itself when this PowerShell process ends, so a window closed or a script killed mid-run
# leaves the desktop as it was. "Back" is the display's saved mode (desktop-res.ps1 -Restore), not a temporary one that was
# already on before the run.
#
# Run with:
#   powershell -ExecutionPolicy Bypass -File .\tools\run-ffx.ps1 [-Desktop 2560x1440]

param(
    [string]$Desktop = ''
)

$ErrorActionPreference = 'Continue'

. (Join-Path $PSScriptRoot 'paths.ps1')
$game   = Get-FfxvrGame
$fh     = Get-FfxvrFh $game   # <game>\fahrenheit, or an override (tools\paths.ps1); a wrong override stops here
$bin    = Join-Path $fh 'bin'
$exe    = Join-Path $game 'FFX.exe'
try { $exe = (Get-Item -LiteralPath $exe -ErrorAction Stop).FullName } catch { }   # a full path: stage 0 is started from its own bin folder
$logDir = Join-Path $FfxvrRepo 'logs'
$stamp  = Get-Date -Format 'yyyyMMdd-HHmmss'
$log    = Join-Path $logDir "run-$stamp.txt"

New-Item -ItemType Directory -Force -Path $logDir | Out-Null

if (-not (Test-Path -LiteralPath (Join-Path $bin 'fhstage0.exe'))) {
    Write-Host "ERROR: fhstage0.exe not found in $bin"
    Write-Host "Double-click Check setup.cmd (or run tools\check-setup.ps1): it says where Fahrenheit is and how to fix it."
    exit 1
}

if (-not (Get-Process -Name steam -ErrorAction SilentlyContinue)) {
    Write-Host 'WARNING: Steam does not look like it is running. The game may refuse to start.'
    Write-Host ''
}

# -Desktop: set here, by this process, because a temporary mode lasts only as long as the process that set it; held while
# the game runs (the pipe below waits for it) and put back in the finally block. The switch is inside the try, and $deskSet
# is true before it starts, so a Ctrl+C at any moment after it (desktop-res's own settling wait included) still puts the
# desktop back; only its answers 1 (refused) and 2 (already at that size) clear it, as nothing was changed then.
$deskRes = Join-Path $PSScriptRoot 'desktop-res.ps1'
$deskSet = $false
$runCode = 0
$w = $null
$pushed = $false
try {
    if ($Desktop) {
        $deskSet = $true
        & $deskRes -Size $Desktop -NoWait
        if ($LASTEXITCODE -eq 1 -or $LASTEXITCODE -eq 2) { $deskSet = $false }   # 2: already at that size, nothing to put back
        if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne 2) {
            Write-Host "ERROR: the desktop could not be set to $Desktop (above). The game was not started."
            exit 1
        }
        Write-Host ''
    }

    # Anything written after this moment is from this run
    $startTime = Get-Date

    Write-Host 'Launching FFX through Fahrenheit...'
    Write-Host 'Close the game normally when you have seen enough.'
    Write-Host 'If the game seems frozen, wait a minute before closing it: Fahrenheit may be writing a crash report.'
    Write-Host ''

    # The console log is UTF-8 (Tee-Object would write UTF-16 in Windows PowerShell 5.1). One writer
    # for the whole run: Fahrenheit echoes every log line to the console (tens of thousands with a
    # texture pack), and opening the file per line would slow the pipe the game writes into.
    try { $w = New-Object IO.StreamWriter($log, $true, $FfxvrUtf8) -ErrorAction Stop; $w.AutoFlush = $true }
    catch { Write-Host "WARNING: can't write $log; the console output is shown but not saved." }
    # The game's full path as stage 0's argument (Fahrenheit 1.0's install guide; a relative one only worked from
    # <game>\fahrenheit\bin). PowerShell quotes an argument with a space in it for a native program by itself.
    Push-Location -LiteralPath $bin
    $pushed = $true
    & .\fhstage0.exe $exe *>&1 | ForEach-Object { $s = "$_"; Write-Host $s; if ($w) { $w.WriteLine($s) } }
    $s = "fhstage0 exit code: $LASTEXITCODE"; Write-Host $s; if ($w) { $w.WriteLine($s) }
    $runCode = $LASTEXITCODE
}
finally {
    if ($w) { $w.Dispose() }
    if ($pushed) { Pop-Location }
    if ($deskSet) { Write-Host ''; Write-Host 'The desktop goes back to its saved mode.'; & $deskRes -Restore }
}

# Gather the logs and captures this run wrote (UI atlas dumps are .dds, bone captures .bin). They
# only appear in four places: the game folder itself (fps60.log), Fahrenheit's logs\<session>\ (its logs and, since
# 0.2.0-alpha.1, FFX VR's; FFX VR's captures since 0.2.0-alpha.2) and crash\, and the VR mod's folder (FFX VR's logs and
# captures only when it could not find the session folder, or from an older FFX VR). Fahrenheit's state folder (the
# settings, the player's own hand packs and FMV depth) is never walked. The rest of the game folder is not walked: a texture pack under
# Fahrenheit's mods holds tens of thousands of files. Paths are kept relative to the game folder (a file in Fahrenheit's
# folder: under fahrenheit\, wherever Fahrenheit is), so two files with the same name don't overwrite each other.
$collected = Join-Path $logDir "run-$stamp-gamelogs"
$ext   = '.log', '.txt', '.bmp', '.dds', '.bin'
$modDir = Join-Path $fh 'mods\ffxvr'
$found = @()
$found += @(Get-ChildItem -LiteralPath $game -File -ErrorAction SilentlyContinue)
foreach ($d in (Join-Path $fh 'logs'), $modDir) {
    if (Test-Path -LiteralPath $d) { $found += @(Get-ChildItem -LiteralPath $d -File -Recurse -ErrorAction SilentlyContinue) }
}
# Fahrenheit's crash logs of this run: crash\*.log only, never a .dmp (the extension list above has no .dmp, and this
# takes .log files alone). Not recursive.
$crashDir = Join-Path $fh 'crash'
$crashLogs = @()
if (Test-Path -LiteralPath $crashDir) {
    $crashLogs = @(Get-ChildItem -LiteralPath $crashDir -File -Filter '*.log' -ErrorAction SilentlyContinue |
                   Where-Object { $_.Extension -ieq '.log' -and $_.LastWriteTime -ge $startTime })
    $found += $crashLogs
}
# Never fmvdepth\ (FMV depth and its previews, made from the game's videos: private; convert.log is not a game log).
# The prefix comes from the normalised mod path (Get-Item's FullName, like the FullName of the files found above; a
# FFXVR_GAME_DIR with forward slashes or '..' would not match otherwise), compared case-insensitively and ending in '\'
# so fmvdepth2\ is not caught. A path component named fmvdepth (an 8.3 short game path, say) is excluded as well.
$gameFull = (Get-Item -LiteralPath $game).FullName.TrimEnd('\')
$fhFull   = $fh.TrimEnd('\')
if (Test-Path -LiteralPath $fh) { $fhFull = (Get-Item -LiteralPath $fh).FullName.TrimEnd('\') }
$depthPfx = $fhFull + '\mods\ffxvr\' + $FfxvrFmvDepthDir + '\'
$found = @($found | Where-Object { $ext -contains $_.Extension.ToLower() -and $_.LastWriteTime -ge $startTime -and
                                   -not $_.FullName.StartsWith($depthPfx, [StringComparison]::OrdinalIgnoreCase) -and
                                   -not (@($_.FullName -split '\\') -contains $FfxvrFmvDepthDir) })

# A file's place under the collected folder: Fahrenheit's files under fahrenheit\ (tested first: by default Fahrenheit is
# inside the game folder), the game folder's own by their path below it. Both prefixes are normalised, like FullName.
function Get-RunRel([string]$Full) {
    if ($Full.StartsWith($fhFull + '\', [StringComparison]::OrdinalIgnoreCase)) { return 'fahrenheit\' + $Full.Substring($fhFull.Length).TrimStart('\') }
    if ($Full.StartsWith($gameFull + '\', [StringComparison]::OrdinalIgnoreCase)) { return $Full.Substring($gameFull.Length).TrimStart('\') }
    return [IO.Path]::GetFileName($Full)
}
foreach ($f in $found) {
    $rel = Get-RunRel $f.FullName       # e.g. fahrenheit\mods\ffxvr\img_final_game.bmp
    $to  = Join-Path $collected $rel
    New-Item -ItemType Directory -Force -Path (Split-Path $to) | Out-Null
    Copy-Item -LiteralPath $f.FullName -Destination $to -Force -ErrorAction SilentlyContinue
    Write-Host ('collected: ' + $rel)
}

# The mod's settings as they are now, beside the logs (no log: the date filter above never takes them). Wherever they are
# (tools\paths.ps1 Get-FfxvrSettingsFile), read shared (the game may still be closing) and written under the same relative
# path below fahrenheit\.
$sf = $null
try { $sf = Get-FfxvrSettingsFile $fh } catch { $sf = $null }
if ($sf -and -not $sf.Error -and $sf.Text) {
    try {
        $sfTo = Join-Path $collected ('fahrenheit\' + $sf.Where)
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $sfTo) | Out-Null
        [IO.File]::WriteAllText($sfTo, $sf.Text, $FfxvrUtf8)
        Write-Host ('collected: fahrenheit\' + $sf.Where + ' (the settings)')
    } catch { Write-Host "settings not collected: $($_.Exception.Message)" }
}

# This run's Fahrenheit session logs folder, zipped as a whole (Fahrenheit's install-structure doc: zip the session's folder
# for a bug report). Its name is the session's start in UTC, cut to the second: 2 s of slack.
$sess = $null; $sessZip = $null
try { $sess = Get-FfxvrLogSession $fh ($startTime.ToUniversalTime().AddSeconds(-2)) } catch { $sess = $null }
if ($sess) {
    $sessZip = Join-Path $logDir ("run-$stamp-fahrenheit-logs-" + $sess.Name + '.zip')
    try {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        if (Test-Path -LiteralPath $sessZip) { Remove-Item -LiteralPath $sessZip -Force }
        [IO.Compression.ZipFile]::CreateFromDirectory($sess.Dir, $sessZip, [IO.Compression.CompressionLevel]::Optimal, $true)
    } catch {
        Write-Host "WARNING: could not zip $($sess.Dir): $($_.Exception.Message)"
        $sessZip = $null
    }
}

Write-Host ''
Write-Host "Console output: $log"
if ($sess) {
    Write-Host "Fahrenheit's logs of this run (Fahrenheit's core.log, the FFX VR module log, ffxvr_diag.log): $($sess.Dir)"
    if ($sessZip) { Write-Host "  zipped for a bug report: $sessZip" }
    # (0.2.0-alpha.2: the developer captures land in the session folder too; pictures and texture dumps show the game)
    $pics = @(Get-ChildItem -LiteralPath $sess.Dir -File -ErrorAction SilentlyContinue | Where-Object { @('.bmp', '.dds') -contains $_.Extension.ToLower() })
    if ($pics.Count -gt 0) { Write-Host "  It holds $($pics.Count) picture(s) or texture dump(s) from the developer captures (.bmp, .dds): they show the game; take them out of the zip before you post it publicly." }
} else {
    Write-Host "Fahrenheit's logs of this run: no session folder with FFX VR's log ($FfxvrModuleLog) started during this run under"
    Write-Host "  $(Join-Path $fh 'logs') (the mod did not load?). Check setup.cmd looks at the newest one."
}
# 0.1.0-alpha.2: a run that ended with an error code points at the setup check (it reads this run's log too)
if ($runCode) { Write-Host "The game ended with an error code. Something's wrong? Double-click Check setup.cmd (or run tools\check-setup.ps1) and send its output." }
# Fahrenheit's crash logs (1.0): say so, and what they are. One can be there although the game did not crash.
if ($crashLogs.Count -gt 0) {
    Write-Host ''
    Write-Host ("Fahrenheit wrote $($crashLogs.Count) crash log(s) during this run (" + (($crashLogs | ForEach-Object { $_.Name }) -join ', ') + '), copied to')
    Write-Host "  $(Join-Path $collected 'fahrenheit\crash')"
    Write-Host '  One can appear although the game went on: Fahrenheit also writes one for an error that the game or a driver handled.'
    Write-Host '  They name Windows user folders (your user name): look before you post one publicly. The .dmp files next to the'
    Write-Host "  originals ($crashDir) were not copied: send a .dmp only privately, and only when asked."
}
if (Test-Path -LiteralPath $collected) {
    Write-Host "Game-side logs: $collected"
} else {
    Write-Host 'Game-side logs: none were written during this run.'
    Write-Host '  (If Fahrenheit expected to write one, this may be the Program Files permission problem.)'
}
