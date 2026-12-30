# install-fahrenheit.ps1
#
# A developer's tool (not in the player zip; players extract Fahrenheit's zip themselves, README section 2).
# Installs Fahrenheit (the mod loader) into the game folder, from one of two sources:
#   -Zip <path>   the official release zip (fahrenheit_release_windows_v<version>.zip from the Fahrenheit
#                 releases page; FFX VR recommends v$FfxvrFhVersion, tools\paths.ps1). The usual way.
#   (no -Zip)     a source build from tools\build-fahrenheit-full.ps1:
#                 _ext\fahrenheit\artifacts\deploy\rel\bin\*
# Either way it goes to <game>\fahrenheit\bin\ (or, with FFXVR_FH_DIR / $FfxvrFhOverride set, to that Fahrenheit folder's
# bin\: tools\paths.ps1 Get-FfxvrFh, which accepts an override only when it already holds a Fahrenheit). The destination
# bin\ is emptied first, so files removed upstream (or from the other source) do not linger. From a zip, fhstart.exe
# (Fahrenheit 1.0's launcher) and legal\ beside its bin\ are copied next to bin\ too.
# config\, mods\, saves\, state\, crash\ and logs\ next to it are never touched.
# Also makes sure mods\loadorder exists, and that dbghelp.dll is present (a load-time
# import of fhstage0.exe that neither the release zip nor a build without Debugging Tools for
# Windows carries; the system's own 32-bit copy works). Prints the installed Fahrenheit version,
# its commit, and whether it is the signed official release.
# Refuses while the game, Fahrenheit's stage 0, Fahrenheit's mod manager (bin\fhmodmgr.exe) or its launcher (fhstart.exe)
# runs: its files are locked then, and the old bin\ would be left half deleted.
#
# Run with:
#   powershell -ExecutionPolicy Bypass -File .\tools\install-fahrenheit.ps1 -Zip <path to the zip>
#   powershell -ExecutionPolicy Bypass -File .\tools\install-fahrenheit.ps1      (the source build in _ext)
# from the repository folder.

param([string]$Zip)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'paths.ps1')
$game = Get-FfxvrGame
$fh   = Get-FfxvrFh $game   # never empty: it exits instead (the delete below is of $fh\bin's contents)
$dst  = Join-Path $fh 'bin'
$tmp  = $null           # the zip's extraction folder; always removed (finally runs on exit too)
# What must be closed: the game, stage 0, the mod manager (it runs from bin\) and Fahrenheit's launcher fhstart.exe (it
# stays open while the manager runs, and its file beside bin\ is replaced from a zip).
$closed = @($FfxvrModExes) + 'fhstart'

try {
    if ($Zip) {
        Assert-FfxvrGameClosed 'Fahrenheit''s files' $closed   # before extracting: nothing to undo then (the mod manager runs from bin\ too)
        if (-not (Test-Path -LiteralPath $Zip -PathType Leaf)) { Write-Host "ERROR: no such file: $Zip"; exit 1 }
        $Zip = (Resolve-Path -LiteralPath $Zip).ProviderPath   # a plain path, also for a UNC share
        Unblock-File -LiteralPath $Zip -ErrorAction SilentlyContinue   # a downloaded zip carries the internet mark onto every file
        $tmp = Join-Path $env:TEMP ('ffxvr-fh-' + [guid]::NewGuid().ToString('N'))
        Write-Host "Extracting $Zip"
        Expand-Archive -LiteralPath $Zip -DestinationPath $tmp
        $s0 = @(Get-ChildItem -LiteralPath $tmp -Recurse -File -Filter 'fhstage0.exe')
        if ($s0.Count -ne 1) {
            Write-Host "ERROR: $Zip has $($s0.Count) fhstage0.exe (expected one, in bin\). Is it the Fahrenheit release zip?"
            exit 1
        }
        $src = $s0[0].DirectoryName          # bin\ at the zip's root for the releases so far; not assumed
    } else {
        $src = Join-Path $FfxvrRepo '_ext\fahrenheit\artifacts\deploy\rel\bin'
    }

    foreach ($f in 'fhstage0.exe', 'fhstage1.dll', 'minhook.x32.dll', 'nethost.dll', 'fh.dll', 'fhr.dll') {
        if (-not (Test-Path -LiteralPath (Join-Path $src $f))) {
            Write-Host "ERROR: $f is missing from $src"
            if ($Zip) { Write-Host '  That zip is not a complete Fahrenheit release.' }
            else      { Write-Host "  Pass -Zip <official release zip> ($FfxvrFhZip), or build Fahrenheit: .\tools\build-fahrenheit-full.ps1" }
            exit 1
        }
    }

    Assert-FfxvrGameClosed 'Fahrenheit''s files' $closed
    Assert-FfxvrWritable $dst                 # probes the nearest existing parent while bin\ doesn't exist yet

    Write-Host "Installing Fahrenheit into $fh"
    New-Item -ItemType Directory -Force -Path $dst | Out-Null
    try {
        Get-ChildItem -LiteralPath $dst -Force | Remove-Item -Recurse -Force
        Get-ChildItem -LiteralPath $src | Copy-Item -Destination $dst -Recurse -Force
    } catch {
        Write-Host "ERROR: $($_.Exception.Message)"
        Write-Host "  $dst is incomplete now. Close anything using it and run install-fahrenheit.ps1 again."
        exit 1
    }
    # Fahrenheit 1.0's zip has its launcher and its licences beside bin\: copied when the zip has them (nothing is deleted).
    if ($Zip) {
        $zipRoot = Split-Path -Parent $src
        $start = Join-Path $zipRoot 'fhstart.exe'
        if (Test-Path -LiteralPath $start -PathType Leaf) { Copy-Item -LiteralPath $start -Destination $fh -Force; Write-Host '  fhstart.exe (Fahrenheit''s launcher: it opens the mod manager)' }
        $legal = Join-Path $zipRoot 'legal'
        if (Test-Path -LiteralPath $legal -PathType Container) { Copy-Item -LiteralPath $legal -Destination $fh -Recurse -Force; Write-Host '  legal\' }
    }
    if (-not (Test-Path -LiteralPath (Join-Path $dst 'dbghelp.dll'))) {
        $sys = Join-Path $env:WINDIR 'SysWOW64\dbghelp.dll'
        if (Test-Path -LiteralPath $sys) { Copy-Item -LiteralPath $sys -Destination $dst; Write-Host '  dbghelp.dll: copied the system''s 32-bit copy' }
        else { Write-Host '  WARNING: dbghelp.dll missing and no SysWOW64 copy found; fhstage0 will not start' }
    }

    $mods = Join-Path $fh 'mods'
    New-Item -ItemType Directory -Force -Path $mods | Out-Null
    $lo = Join-Path $mods 'loadorder'
    if (-not (Test-Path -LiteralPath $lo)) { Set-Content -LiteralPath $lo -Value @() -Encoding ascii; Write-Host '  created mods\loadorder (empty; build-mod.ps1 adds ffxvr)' }

    Write-Host ('  {0} files in {1}' -f @(Get-ChildItem -LiteralPath $dst -Recurse -File).Count, $dst)
    $i = Get-FfxvrFhInfo $dst
    if ($i) {
        $note = if (-not $i.Tested) { ' - NOT a release FFX VR is tested with (it recommends release v' + $FfxvrFhVersion + ', ' + $FfxvrFhCommit.Substring(0, 7) + ')' } else { '' }
        Write-Host "  Fahrenheit $($i.Text)$note"
    }
    Write-Host 'Done. Next: .\tools\build-mod.ps1'
} finally {
    if ($tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }
}
