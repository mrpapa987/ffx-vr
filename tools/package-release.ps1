# package-release.ps1
#
# Builds the mod and packs a release zip for players, who install it without building anything:
#
#   dist\ffx-vr-<label>.zip
#     ffx-vr-<label>\
#       Install.cmd, Check setup.cmd, Play.cmd   (from packaging\, CRLF) double-click launchers for install-mod.ps1,
#                              check-setup.ps1 and run-ffx.ps1: a double-clicked .ps1 opens in Notepad (GitHub #2)
#       Make 3D movies.cmd, Make my hands.cmd     (0.2.0-alpha.1, the same way) for convert-fmv-depth.ps1 (the depth for
#                              "Movies in 3D") and import-hands.ps1 (a hand pack from the player's own .obj)
#       README.md              packaging\README-zip.md with the version filled in (its image links ../docs/img/ -> docs/img/)
#       TESTING.md             docs\tester-checklist.md (its image links img/ -> docs/img/): what a tester tries and sends back
#       LICENSE, THIRD-PARTY-NOTICES
#       docs\img\              controls.png, controls-chords.png (the controller diagrams the README and TESTING.md show)
#       mod\ffxvr\             ffxvr.dll (+ deps/runtimeconfig/manifest json), ffxvr.pdb (0.2.0-alpha.1: Fahrenheit's
#                              distribution guide asks for it, to read crash dumps; path-mapped, see below), ffxvr_native.dll,
#                              openxr_loader.dll, hands\generic-glove\ and hands\generic\ (our generic hand packs, MIT:
#                              an allowlist, tools\paths.ps1 $FfxvrHandPacks; a guard below fails on anything else there)
#       tools\                 install-mod.ps1 (from packaging\), check-setup.ps1, paths.ps1, run-ffx.ps1, import-hands.ps1 and
#                              hands\{import-hands,objio,handlib,preview-pack}.py (VR hands: make a pack from your own model),
#                              game-settings.ps1, desktop-res.ps1, import-steam-saves.ps1, export-save-to-steam.ps1,
#                              install-texture-pack.ps1, set-logging.ps1, convert-fmv-depth.ps1 and fmvdepth\*.py (the FMV
#                              depth converter, our own code, by name: $FmvTools below; never its tests, never any depth)
#   dist\ffx-vr-<label>.zip.sha256
#   dist\ffxvr.zip (+ .sha256)   0.2.0-alpha.1: the same mod folder alone, for Fahrenheit's mod manager (Mods > Install Mod),
#                              in the layout Fahrenheit's distribution guide gives: {MOD_ID}.zip holding one {MOD_ID}\ folder
#                              with the manifest, deps / runtimeconfig json, the DLL and the pdb, plus our own files the
#                              mod needs in its folder (ffxvr_native.dll, openxr_loader.dll, hands\generic-glove\ and
#                              hands\generic\). The manager unzips it, takes the one folder at the top (its first one when the
#                              top holds no file), reads *.manifest.json there and copies that folder into
#                              mods\<manifest Id>\, overwriting files of the same name and deleting none (its
#                              src\modmgr\src\manager.cs, install_mod). So: exactly ffxvr\ at the top, no file beside it, and
#                              nothing the player keeps in the mod folder (no old ffxvr.ini; no logs, captures, art,
#                              fmvdepth). The settings are in Fahrenheit's state folder since 0.2.0-alpha.1, which no zip
#                              of ours holds. No Fahrenheit DLL (its guide: never).
#                              It skips Install.cmd's checks: docs\release.md says what a manager user loses.
#   dist\ffxvr-target-art-<label>.zip (+ .sha256)   OPTIONAL, a separate download: the owner's AI-generated art, never in
#                              the repository or in the mod's zip: the Bushido target art pack (the medallions), from
#                              <game>\fahrenheit\mods\ffxvr\art\targets\ or -ArtDir, and the overdrive bar art pack (Tidus's
#                              Swordplay bar, Lulu's countdown), from <game>\fahrenheit\mods\ffxvr\art\odbar\ or -BarArtDir; it
#                              mirrors the mod zip's layout, ffx-vr-<label>\mod\ffxvr\art\targets\ (8 PNGs, arrow.png when there,
#                              ART-NOTICE.txt) and ...\art\odbar\ (7 PNGs, ART-NOTICE.txt), so extracting both zips into one folder
#                              and running install-mod installs the art too. Each pack goes in when it is complete; neither:
#                              skipped with a note, never a failure. -NoArt skips it.
#
# Fahrenheit and FFX-60fps are NOT included: they are separate projects with their own licences
# and releases (see docs\release.md); no Fahrenheit DLL either (its distribution guide: never ship it). No settings, logs or
# captures are included, and nothing is taken from the game folder: everything comes from this repository's build output.
# ffxvr.pdb is included; ffxvr_native.pdb is not (yet: docs\fahrenheit-1.0.md, "Deferred"). Before zipping, every file of
# the mod folder is scanned for a personal path (the builder's user folder, any \Users\ path; and the path each DLL gives
# for its pdb): a hit stops the package (ffxvr.csproj's PathMap and the native project's /PDBALTPATH keep them out).
# Never FMV depth (fmvdepth\, *.fvd) or previews: they are made on a player's PC from the game's videos (a guard below
# fails the package if any turns up). The FMV depth converter itself (convert-fmv-depth.ps1, tools\fmvdepth\'s .py files by
# name) is in the zip from 0.2.0-alpha.1: it downloads Video-Depth-Anything's code and Small weights (Apache-2.0) and PyTorch
# on the player's PC at its first run (THIRD-PARTY-NOTICES); the guard allows exactly those .py files under tools\fmvdepth\.
#
# <label> is -Version if given, otherwise the csproj <Version> plus the git commit, e.g.
# 0.1.0-alpha.2-b993ffc ("-dirty" is added when there are uncommitted changes). For the release itself pass
# -Version equal to the csproj <Version> (e.g. -Version 0.1.0-alpha.2), so the zip is named like the tag v0.1.0-alpha.2.
#
# Run with:
#   powershell -ExecutionPolicy Bypass -File .\tools\package-release.ps1 [-Version 0.1.0-alpha.2] [-SkipBuild] [-OutDir <folder>]
#              [-ArtDir <folder with the 8 PNGs>] [-BarArtDir <folder with the 7 bar PNGs>] [-NoArt]

param(
    [string]$Version = '',
    [switch]$SkipBuild,
    [string]$OutDir = '',
    [string]$ArtDir = '',
    [string]$BarArtDir = '',
    [switch]$NoArt
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'paths.ps1')
$proj  = $FfxvrRepo
$modId = 'ffxvr'
if (-not $OutDir) { $OutDir = Join-Path $proj 'dist' }
$OutDir = [IO.Path]::GetFullPath($(if ([IO.Path]::IsPathRooted($OutDir)) { $OutDir } else { Join-Path (Get-Location).Path $OutDir }))

function Fail($msg) { Write-Host ''; Write-Host "ERROR: $msg"; Write-Host 'No package made.'; exit 1 }

# Git is optional here. Run it with errors relaxed: in Windows PowerShell 5.1 a redirected stderr
# line (even 2>$null) is an error record, and under ErrorActionPreference Stop the first one
# ("not a git repository", "dubious ownership") would end the script. $null when git fails.
function Invoke-GitQuiet {
    $ErrorActionPreference = 'Continue'
    $out = & git @args 2>$null
    if ($LASTEXITCODE -ne 0) { return $null }
    return $out
}

# ---------------------------------------------------------------- build
if (-not $SkipBuild) {
    Write-Host '[build] tools\build-mod.ps1 -NoDeploy'
    $host_exe = (Get-Process -Id $PID).Path
    & $host_exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot 'build-mod.ps1') -NoDeploy
    if ($LASTEXITCODE -ne 0) { Fail 'the build failed (see the log above).' }
    Write-Host ''
}

# ---------------------------------------------------------------- build outputs
$natDll = Join-Path $proj 'src\native\bin\Win32\Release\ffxvr_native.dll'
if (-not (Test-Path $natDll)) { Fail "ffxvr_native.dll not found at $natDll. Build first." }

# The managed output: the newest ffxvr.dll with a manifest beside it, never a Debug build (one
# from Visual Studio can be newer), and only a build for $FfxvrTfm: an older build for an older Fahrenheit is never packed
# (tools\paths.ps1 Get-FfxvrManagedBuilds, shared with build-mod; the Debug test runs on the path below src\managed).
$srcMgd = Join-Path $proj 'src\managed'
$mgd = @(Get-FfxvrManagedBuilds $srcMgd $modId | Where-Object { Test-Path -LiteralPath (Join-Path $_.DirectoryName "$modId.manifest.json") } |
         Sort-Object LastWriteTime -Descending)
if ($mgd.Count -eq 0) { Fail "no Release $modId.dll with a manifest under src\managed (in a \$FfxvrTfm\ folder). Build first." }
$mgdDir = $mgd[0].DirectoryName
Write-Host "Mod files from: $mgdDir"
if ($mgd.Count -gt 1) { Write-Host ('  (also found, older: ' + (($mgd | Select-Object -Skip 1 | ForEach-Object { $_.DirectoryName }) -join '; ') + ')') }
$mgdFiles = @("$modId.dll", "$modId.pdb", "$modId.deps.json", "$modId.runtimeconfig.json", "$modId.manifest.json")
foreach ($f in $mgdFiles) {
    if (-not (Test-Path (Join-Path $mgdDir $f))) { Fail "$f missing from $mgdDir" }
}

$oxrDll = Get-ChildItem (Join-Path $proj '_ext\openxr\loader') -Recurse -Filter 'openxr_loader.dll' -ErrorAction SilentlyContinue |
          Where-Object { $_.FullName -match '\\Win32\\release\\bin\\' } | Select-Object -First 1
if (-not $oxrDll) { Fail 'no 32-bit openxr_loader.dll under _ext\openxr\loader. Run tools\build-mod.ps1 once.' }

# With -SkipBuild, make sure the binaries are not older than the source.
if ($SkipBuild) {
    $newestSrc = Get-ChildItem (Join-Path $proj 'src') -Recurse -File -Include *.cpp, *.h, *.cs, *.csproj, *.vcxproj |
                 Where-Object { $_.FullName -notmatch '\\(bin|obj)\\' } |
                 Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $oldestBin = @((Get-Item $natDll), (Get-Item (Join-Path $mgdDir "$modId.dll"))) | Sort-Object LastWriteTime | Select-Object -First 1
    if ($newestSrc -and $newestSrc.LastWriteTime -gt $oldestBin.LastWriteTime) {
        Fail ("$($newestSrc.Name) is newer than $($oldestBin.Name): the build is stale. Run without -SkipBuild.")
    }
}

# ---------------------------------------------------------------- version
$csproj = Join-Path $proj 'src\managed\ffxvr.csproj'
$csVer  = ([xml](Get-Content $csproj -Raw)).Project.PropertyGroup | ForEach-Object { $_.Version } |
          Where-Object { $_ } | Select-Object -First 1
if (-not $csVer) { $csVer = '0.0.0' }

$commit = 'unknown'; $short = 'nogit'; $dirty = $false
if (Get-Command git -ErrorAction SilentlyContinue) {
    $c = Invoke-GitQuiet -C $proj rev-parse HEAD
    if ($c) {
        $commit = "$c".Trim(); $short = $commit.Substring(0, 7)
        $dirty = [bool](Invoke-GitQuiet -C $proj status --porcelain --untracked-files=no)
    }
}
if ($Version) {
    $label = $Version
    if ($Version -ne $csVer) { Write-Host "WARNING: -Version $Version is not ffxvr.csproj's <Version> ${csVer}: the overlay and the logs will say $csVer." }
} else { $label = "$csVer-$short" }
if ($dirty) {
    $label += '-dirty'
    Write-Host 'WARNING: uncommitted changes. The zip is labelled -dirty; commit first for a real release.'
}
$label = $label -replace '[^A-Za-z0-9._+-]', '-'

# The Fahrenheit release this build is meant for (tools\paths.ps1), and a warning when the packages
# it was compiled against did not come from nuget.org (a local Fahrenheit build shares the version).
$fhCommit  = $FfxvrFhCommit
$fhRelease = "v$FfxvrFhVersion"
$fhSdkVer  = ((([xml](Get-Content -LiteralPath $csproj -Raw)).Project.Sdk) -split '/')[1]
if ($fhSdkVer -ne $FfxvrFhVersion) { Fail "ffxvr.csproj builds against Fahrenheit.Sdk '$fhSdkVer', tools\paths.ps1 says $FfxvrFhVersion." }
foreach ($id in 'fahrenheit.sdk', 'fahrenheit') {
    $from = $null
    try { $from = (Get-Content -LiteralPath (Join-Path $proj "_ext\nuget\$id\$FfxvrFhVersion\.nupkg.metadata") -Raw -ErrorAction Stop | ConvertFrom-Json).source } catch { }
    if ($from -notmatch 'api\.nuget\.org') {
        Write-Host "WARNING: $id $FfxvrFhVersion in _ext\nuget came from '$from', not nuget.org (see build-mod's log)."
        Write-Host "         The README will still name release $fhRelease."
    }
}

# ---------------------------------------------------------------- stage
$name  = "ffx-vr-$label"
$stage = Join-Path $OutDir '_stage'
$root  = Join-Path $stage $name
if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
$modDst   = Join-Path $root "mod\$modId"
$toolsDst = Join-Path $root 'tools'
New-Item -ItemType Directory -Force -Path $modDst, $toolsDst | Out-Null

foreach ($f in $mgdFiles) { Copy-Item (Join-Path $mgdDir $f) -Destination $modDst }
Copy-Item $natDll          -Destination $modDst
Copy-Item $oxrDll.FullName -Destination $modDst
# VR hands: only the shipped hand packs, from the repository (never from a game folder, where a user's own packs live).
foreach ($pk in $FfxvrHandPacks) {
    $from = Join-Path $proj "assets\hands\$pk"
    foreach ($f in 'hand.json', 'right.glb') { if (-not (Test-Path -LiteralPath (Join-Path $from $f))) { Fail "assets\hands\$pk\$f is missing (tools\hands\make-generic-hand.py writes it)" } }
    $to = Join-Path $modDst "hands\$pk"
    New-Item -ItemType Directory -Force -Path $to | Out-Null
    Get-ChildItem -LiteralPath $from -File | Copy-Item -Destination $to
}
# Guard: under hands\ only the allowlisted folders, and nothing marked private (a pack made from a user's own model, often
# game-derived, must never ship: tools\hands\ marks those with "private": true and PRIVATE-do-not-share.txt).
$handsDst = Join-Path $modDst 'hands'
foreach ($f in @(Get-ChildItem -LiteralPath $handsDst -Recurse -File -ErrorAction SilentlyContinue)) {
    $rel = $f.FullName.Substring($handsDst.Length + 1); $top = ($rel -split '[\\/]')[0]
    if ($FfxvrHandPacks -notcontains $top) { Fail "hands\$rel is not one of the shipped hand packs ($($FfxvrHandPacks -join ', '))" }
    if ($f.Name -eq 'PRIVATE-do-not-share.txt' -or $f.Name -like '*.private.glb') { Fail "hands\$rel is marked private" }
    if ($f.Name -eq 'hand.json' -and ([IO.File]::ReadAllText($f.FullName) -match '"private"\s*:\s*true')) { Fail "hands\$rel says it is private" }
}

foreach ($f in 'paths.ps1', 'run-ffx.ps1', 'check-setup.ps1', 'game-settings.ps1', 'desktop-res.ps1', 'import-steam-saves.ps1',
               'export-save-to-steam.ps1', 'install-texture-pack.ps1', 'set-logging.ps1', 'convert-fmv-depth.ps1') {
    $p = Join-Path $PSScriptRoot $f
    if (-not (Test-Path $p)) { Fail "tools\$f is missing" }
    Copy-Item $p -Destination $toolsDst
}
Copy-Item (Join-Path $proj 'packaging\install-mod.ps1') -Destination $toolsDst
# The double-click launchers (0.1.0-alpha.2, GitHub #2) at the root, written with CRLF line ends whatever git checked out
# (cmd.exe misreads a batch file with LF alone).
foreach ($f in 'Install.cmd', 'Check setup.cmd', 'Play.cmd', 'Make 3D movies.cmd', 'Make my hands.cmd') {
    $p = Join-Path $proj "packaging\$f"
    if (-not (Test-Path -LiteralPath $p)) { Fail "packaging\$f is missing" }
    $t = [IO.File]::ReadAllText($p) -replace "`r`n", "`n" -replace "`n", "`r`n"
    if ($t -match '[^\x00-\x7F]') { Fail "packaging\$f is not plain ASCII (cmd.exe would misread it)" }
    [IO.File]::WriteAllText((Join-Path $root $f), $t, (New-Object Text.ASCIIEncoding))
}
# VR hands S3: the importer for a player's own model (the scripts only, by name: never a pack, a model or a cache).
Copy-Item (Join-Path $PSScriptRoot 'import-hands.ps1') -Destination $toolsDst
New-Item -ItemType Directory -Force -Path (Join-Path $toolsDst 'hands') | Out-Null
foreach ($f in 'import-hands.py', 'objio.py', 'handlib.py', 'preview-pack.py') {
    $p = Join-Path $PSScriptRoot "hands\$f"
    if (-not (Test-Path -LiteralPath $p)) { Fail "tools\hands\$f is missing" }
    Copy-Item -LiteralPath $p -Destination (Join-Path $toolsDst 'hands')
}
# The FMV depth converter (0.2.0-alpha.1): its own .py files by name (never tests\, never anything it made).
$FmvTools = @('convert.py', 'vbf.py', 'fvd.py', 'depthproc.py', 'window.py', 'media.py', 'vda_model.py', 'preview.py', 'fvd_stats.py')
$fmvDst = Join-Path $toolsDst $FfxvrFmvDepthDir
New-Item -ItemType Directory -Force -Path $fmvDst | Out-Null
foreach ($f in $FmvTools) {
    $p = Join-Path $PSScriptRoot "$FfxvrFmvDepthDir\$f"
    if (-not (Test-Path -LiteralPath $p)) { Fail "tools\$FfxvrFmvDepthDir\$f is missing" }
    Copy-Item -LiteralPath $p -Destination $fmvDst
}
# Guard over the whole staged tree: no private marker anywhere, and no .glb outside the shipped hand packs.
foreach ($f in @(Get-ChildItem -LiteralPath $root -Recurse -File)) {
    $rel = $f.FullName.Substring($root.Length + 1)
    if ($f.Name -eq 'PRIVATE-do-not-share.txt' -or $f.Name -like '*.private.glb') { Fail "$rel is marked private" }
    # Fahrenheit.Sdk 1.0 packs a .nupkg / .snupkg on every build: never part of the player zip.
    if (@('.nupkg', '.snupkg') -contains $f.Extension.ToLowerInvariant()) { Fail "${rel}: a NuGet package from the build does not belong in the zip" }
    if ($f.Extension -eq '.glb' -and -not $f.FullName.StartsWith($handsDst + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { Fail "${rel}: a .glb outside mod\$modId\hands\" }
    # FMV depth (tools\paths.ps1 $FfxvrFmvDepthDir) is made on a player's PC from the game's videos and must never ship:
    # no .fvd, no fmvdepth\ folder (the depth or its previews), no video. The converter's own files are the one exception:
    # exactly tools\fmvdepth\<one of $FmvTools> (no subfolder, nothing else there).
    $parts = @($rel -split '[\\/]')
    $fmvTool = $parts.Count -eq 3 -and $parts[0] -eq 'tools' -and $parts[1] -eq $FfxvrFmvDepthDir -and $FmvTools -contains $parts[2]
    if ($parts -contains $FfxvrFmvDepthDir -and -not $fmvTool) { Fail "${rel}: under a $FfxvrFmvDepthDir\ folder (FMV depth or previews made from the game's videos)" }
    if (@('.fvd', '.part', '.mp4', '.webm', '.bik', '.npz', '.exr') -contains $f.Extension.ToLowerInvariant()) { Fail "${rel}: FMV depth, a preview or a video does not belong in the zip" }
    # The Bushido target art pack (<mod>\art\targets\, assets\art\) is the owner's own AI-generated art: never in the zip.
    if (@($rel -split '[\\/]') -contains 'art') { Fail "${rel}: under an art\ folder (the local target art pack is never shipped)" }
}

foreach ($f in 'LICENSE', 'THIRD-PARTY-NOTICES') {
    $p = Join-Path $proj $f
    if (-not (Test-Path $p)) { Fail "$f is missing from the repository root" }
    Copy-Item $p -Destination $root
}

$readme = [IO.File]::ReadAllText((Join-Path $proj 'packaging\README-zip.md'))
$readme = $readme.Replace('{VERSION}', $label).Replace('{COMMIT}', $short).
                  Replace('{DATE}', (Get-Date -Format 'yyyy-MM-dd')).Replace('{FAHRENHEIT_COMMIT}', $fhCommit).
                  Replace('{FAHRENHEIT_RELEASE}', $fhRelease)
# In the repository the README sits in packaging\ and shows the diagrams as ../docs/img/...; in the zip it is at the root.
$readme = $readme.Replace('](../docs/img/', '](docs/img/')
[IO.File]::WriteAllText((Join-Path $root 'README.md'), $readme, (New-Object Text.UTF8Encoding $false))

# The controller diagrams (docs\img\, the PNGs the README shows) and the tester checklist (as TESTING.md at the root; in the
# repository it sits in docs\ and shows the diagrams as img/...).
$imgDst = Join-Path $root 'docs\img'
New-Item -ItemType Directory -Force -Path $imgDst | Out-Null
foreach ($f in 'controls.png', 'controls-chords.png') {
    $p = Join-Path $proj "docs\img\$f"
    if (-not (Test-Path -LiteralPath $p)) { Fail "docs\img\$f is missing" }
    Copy-Item -LiteralPath $p -Destination $imgDst
}
$checklist = Join-Path $proj 'docs\tester-checklist.md'
if (-not (Test-Path -LiteralPath $checklist)) { Fail 'docs\tester-checklist.md is missing' }
$testing = [IO.File]::ReadAllText($checklist).Replace('](img/', '](docs/img/')
[IO.File]::WriteAllText((Join-Path $root 'TESTING.md'), $testing, (New-Object Text.UTF8Encoding $false))

# ---------------------------------------------------------------- no personal paths (0.2.0-alpha.1)
# A folder of the PC that built the mod must never ship inside a binary: the pdb's source file names, the pdb path a DLL
# names in its debug directory, [CallerFilePath] strings. ffxvr.csproj maps the repository to /_/ (PathMap) and the native
# project names only its pdb's file name (/PDBALTPATH); this checks the result, over every file of mod\ffxvr\ (the same
# files go into the mod manager's zip below). Read as bytes three ways: Latin-1 (ASCII and UTF-8 text), and UTF-16 from an
# even and from an odd offset (the DLL's user-string heap is not aligned). Searched for:
#   - the builder's user folder ($env:USERPROFILE), with \ or /, any letter case: a hit stops the package, in any file;
#   - any \Users\<name>\ path (C:\Users\..., \Users\..., /Users/...): stops the package in our own files; in
#     openxr_loader.dll (Khronos's prebuilt binary from NuGet, shipped as it is: not built on this PC) it is only reported;
#   - in a portable pdb a path is also stored split into its parts, each a length-prefixed string: the parts "Users" and
#     the user folder's own name are looked for that way too (pdb files only: ffxvr.dll names its author, which may be the
#     same word as a Windows user name);
#   - the pdb path in each DLL's debug directory (CodeView "RSDS"): printed; a full local path (a drive letter, \\server)
#     in one of our two DLLs stops the package.
$l1 = [Text.Encoding]::GetEncoding(28591)
$profileDir = "$env:USERPROFILE".TrimEnd('\', '/')
$profileLeaf = ''
if ($profileDir) { $profileLeaf = Split-Path -Leaf $profileDir }
# The user folder as it can appear: with \ or /, and each also as its UTF-8 bytes read as Latin-1 (the form a UTF-8 path
# takes in $texts[0] when the folder's name has a letter outside ASCII; the same string otherwise).
$profileForms = @()
if ($profileDir) {
    foreach ($p in @($profileDir, ($profileDir -replace '\\', '/'))) {
        foreach ($q in @($p, $l1.GetString([Text.Encoding]::UTF8.GetBytes($p)))) { if ($profileForms -notcontains $q) { $profileForms += $q } }
    }
}
# The pdb's length-prefixed path part named like the user folder: only for a name of 4 or more letters. A shorter one
# (a, pc, dev) turns up by chance in a binary of a few MB (a length byte followed by those letters, any case) and would
# stop every release; a path under the user folder is still caught by the "Users" part and the full-path search.
$leafPartCheck = $profileLeaf -and $profileLeaf.Length -ge 4 -and $profileLeaf.Length -lt 128
$ourBins = @("$modId.dll", "$modId.pdb", 'ffxvr_native.dll')
$pathHits = New-Object System.Collections.Generic.List[string]
Write-Host ''
Write-Host "[paths] scanning mod\$modId\ for personal paths (your user folder: $(if ($profileDir) { $profileDir } else { 'unknown' }); any \Users\ path)"
if ($profileLeaf -and -not $leafPartCheck) { Write-Host "  (your user folder's name, $profileLeaf, is too short to look for as a pdb path part: the other checks still run)" }
foreach ($f in @(Get-ChildItem -LiteralPath $modDst -Recurse -File)) {
    $rel = $f.FullName.Substring($modDst.Length + 1)
    $bytes = [IO.File]::ReadAllBytes($f.FullName)
    $texts = @($l1.GetString($bytes), [Text.Encoding]::Unicode.GetString($bytes))
    if ($bytes.Length -gt 1) { $texts += [Text.Encoding]::Unicode.GetString($bytes, 1, $bytes.Length - 1) }
    $found = New-Object System.Collections.Generic.List[string]
    $generic = New-Object System.Collections.Generic.List[string]
    foreach ($t in $texts) {
        if ($profileDir) {
            foreach ($p in $profileForms) {
                if ($t.IndexOf($p, [StringComparison]::OrdinalIgnoreCase) -ge 0) { if (-not $found.Contains("your user folder ($profileDir)")) { $found.Add("your user folder ($profileDir)") } }
            }
        }
        foreach ($m in [regex]::Matches($t, '(?i)(?:[A-Za-z]:)?[\\/]Users[\\/][^\\/\x00-\x1F]{1,40}[\\/]')) {
            if (-not $generic.Contains($m.Value)) { $generic.Add($m.Value) }
        }
    }
    if ($f.Extension -ieq '.pdb') {
        $t = $texts[0]
        if ($t.IndexOf("$([char]5)Users", [StringComparison]::OrdinalIgnoreCase) -ge 0) { $generic.Add('a path part "Users"') }
        if ($leafPartCheck) {
            $leaf8 = $l1.GetString([Text.Encoding]::UTF8.GetBytes($profileLeaf))
            if ($leaf8.Length -lt 128 -and $t.IndexOf("$([char]($leaf8.Length))$leaf8", [StringComparison]::OrdinalIgnoreCase) -ge 0) { $found.Add("a path part named like your user folder ($profileLeaf)") }
        }
    }
    $own = $ourBins -contains $rel
    $cv = ''
    if (@('.dll', '.exe') -contains $f.Extension.ToLowerInvariant()) {
        $mc = [regex]::Match($texts[0], 'RSDS[\s\S]{20}([\x20-\x7E]{1,259}?\.[Pp][Dd][Bb])\x00')
        $cv = if ($mc.Success) { $mc.Groups[1].Value } else { '(none)' }
        if ($own -and $mc.Success -and $cv -match '^([A-Za-z]:|[\\/]{2})') { $found.Add("a full local pdb path ($cv)") }
    }
    $line = '  {0,-40} {1,12:N0} bytes' -f $rel, $bytes.Length
    if ($cv) { $line += "   pdb named in it: $cv" }
    Write-Host $line
    foreach ($h in $found) { $pathHits.Add("${rel}: $h") }
    if ($generic.Count -gt 0) {
        if ($own -or $rel -notlike '*.dll') { foreach ($h in $generic) { $pathHits.Add("${rel}: $h") } }
        else { Write-Host ('    note: {0} (a third-party binary, shipped as it is; not built on this PC): {1}' -f $rel, ($generic -join ', ')) }
    }
}
if ($pathHits.Count -gt 0) {
    foreach ($h in $pathHits) { Write-Host "  FOUND  $h" }
    Fail ("a personal path is in the mod's files (above). Build again with tools\build-mod.ps1 (ffxvr.csproj's PathMap, the native " +
          "project's /PDBALTPATH) from a clean bin\ and obj\; for another file, find where it comes from.")
}
Write-Host '[paths] none found'

# ---------------------------------------------------------------- the mod manager's zip (0.2.0-alpha.1)
# mod\ffxvr\ as it was staged and checked above, zipped with its folder name at the top (see the header). Guards first:
# the manifest's Id is the folder's name (the manager installs into mods\<Id>), every file there is one the mod needs or
# one of the shipped hand packs, and none is a Fahrenheit file, a setting, a log or a capture.
$mmName = "$modId.zip"
$mmZip  = Join-Path $OutDir $mmName
$mf = $null
try { $mf = [IO.File]::ReadAllText((Join-Path $modDst "$modId.manifest.json")) | ConvertFrom-Json } catch { $mf = $null }
if ($null -eq $mf -or "$($mf.Id)" -cne $modId) { Fail "mod\$modId\$modId.manifest.json does not say Id `"$modId`" (the mod manager installs into mods\<Id>)" }
$mmAllowed = @($mgdFiles + @('ffxvr_native.dll', 'openxr_loader.dll'))
foreach ($f in @(Get-ChildItem -LiteralPath $modDst -Recurse -File)) {
    $rel = $f.FullName.Substring($modDst.Length + 1)
    $top = ($rel -split '[\\/]')[0]
    if ($top -eq 'hands') {
        $pk = ($rel -split '[\\/]')[1]
        if ($FfxvrHandPacks -notcontains $pk) { Fail "mod\$modId\$rel is not in a shipped hand pack" }
        continue
    }
    if ($f.Name -match '^(fh|fhr|fhstage\d|Fahrenheit[^\\/]*|Hexa\.NET\.[^\\/]*)\.(dll|exe)$') { Fail "mod\$modId\${rel}: a Fahrenheit file (never shipped with a mod)" }
    if ($mmAllowed -notcontains $rel) { Fail "mod\$modId\$rel is not one of the mod's files ($($mmAllowed -join ', '), hands\)" }
}
# ---------------------------------------------------------------- zip
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$zip = Join-Path $OutDir "$name.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }
Add-Type -AssemblyName System.IO.Compression.FileSystem
[IO.Compression.ZipFile]::CreateFromDirectory($root, $zip, [IO.Compression.CompressionLevel]::Optimal, $true)

# The mod manager's zip: mod\ffxvr\ as staged and checked above, with its folder name at the top (the guards ran before
# the player zip was made).
if (Test-Path -LiteralPath $mmZip) { Remove-Item -LiteralPath $mmZip -Force }
[IO.Compression.ZipFile]::CreateFromDirectory($modDst, $mmZip, [IO.Compression.CompressionLevel]::Optimal, $true)
Remove-Item $stage -Recurse -Force
$mmTop = $null
$zm = [IO.Compression.ZipFile]::OpenRead($mmZip)
try {
    $mmTop = @($zm.Entries | ForEach-Object { ($_.FullName -replace '\\', '/').Split('/')[0] } | Sort-Object -Unique)
    $mmHasManifest = @($zm.Entries | Where-Object { ($_.FullName -replace '\\', '/') -ceq "$modId/$modId.manifest.json" }).Count -eq 1
} finally { $zm.Dispose() }
if ($mmTop.Count -ne 1 -or $mmTop[0] -cne $modId -or -not $mmHasManifest) { Fail "$mmName does not hold exactly one $modId\ folder with $modId.manifest.json in it (top: $($mmTop -join ', '))" }
$mmHash = (Get-FileHash $mmZip -Algorithm SHA256).Hash.ToLower()
Set-Content -Path "$mmZip.sha256" -Value "$mmHash  $mmName" -Encoding ascii

$hash = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLower()
Set-Content -Path "$zip.sha256" -Value "$hash  $name.zip" -Encoding ascii

# ---------------------------------------------------------------- report
Write-Host ''
Write-Host ('=' * 70)
Write-Host "Package: $zip"
Write-Host ('  {0:N0} KB   sha256 {1}' -f ((Get-Item $zip).Length / 1KB), $hash)
Write-Host "  version $label   commit $short   Fahrenheit $($fhCommit.Substring(0, [Math]::Min(7, $fhCommit.Length)))"
Write-Host ''
$z = [IO.Compression.ZipFile]::OpenRead($zip)
try { $z.Entries | Sort-Object FullName | ForEach-Object { Write-Host ('  {0,10:N0}  {1}' -f $_.Length, $_.FullName) } }
finally { $z.Dispose() }
Write-Host ''
Write-Host 'Players: extract it anywhere, then follow README.md (double-click Install.cmd, then Play.cmd).'
Write-Host ''
Write-Host "For Fahrenheit's mod manager (Mods > Install Mod): $mmZip"
Write-Host ('  {0:N0} KB   sha256 {1}' -f ((Get-Item $mmZip).Length / 1KB), $mmHash)
$z = [IO.Compression.ZipFile]::OpenRead($mmZip)
try { $z.Entries | Sort-Object FullName | ForEach-Object { Write-Host ('  {0,10:N0}  {1}' -f $_.Length, $_.FullName) } }
finally { $z.Dispose() }
Write-Host '  It skips Install.cmd''s checks (docs\release.md): attach it next to the player zip, not instead of it.'

# ---------------------------------------------------------------- the optional target art zip (a separate download)
# The target art packs (the Bushido targets, the overdrive bar) are the owner's own AI-generated art: never in the repository,
# never in the mod's zip (the guard above fails on any art\ folder there). This step only packs them as their own optional zip,
# each pack when it is complete. Anything wrong: a note, never a failure.
$artFiles = @('frame.png', 'glow.png', 'halo.png', 'swirl.png', 'back.png', 'edge.png', 'burst.png', 'sparks.png')
$artNotice = 'Generated with Google Gemini and upscaled with Upscayl by the project owner; AI-generated; no rights claimed, free to use. Optional: without it the mod draws plain targets.'
$barFiles = @('frame.png', 'track_fill.png', 'track_empty.png', 'plate.png', 'zone.png', 'cursor_down.png', 'cursor_up.png')   # (tools\target-art\bar_art.py's output)
$barNotice = 'Generated with AI by the project owner (a sprite sheet, cut with tools\target-art\bar_art.py); AI-generated; no rights claimed, free to use. Optional: without it the mod draws its plain overdrive bar.'
# The sizes the mod accepts (width, smallest and largest height): ffxvr_odtarget.h odt::art::size_bad (1024 x 1024; the edge
# strip 1024 x 32..512) and ffxvr_odbar.h odb::cell. A pack the mod would refuse is not packed (review S3).
$artSizes = @{ 'frame.png' = @(1024, 1024, 1024); 'glow.png' = @(1024, 1024, 1024); 'halo.png' = @(1024, 1024, 1024); 'swirl.png' = @(1024, 1024, 1024);
               'back.png' = @(1024, 1024, 1024); 'edge.png' = @(1024, 32, 512); 'burst.png' = @(1024, 1024, 1024); 'sparks.png' = @(1024, 1024, 1024) }
$barSizes = @{ 'frame.png' = @(1024, 112, 112); 'track_fill.png' = @(1024, 96, 96); 'track_empty.png' = @(1024, 96, 96); 'plate.png' = @(1024, 160, 160);
               'zone.png' = @(512, 224, 224); 'cursor_down.png' = @(256, 208, 208); 'cursor_up.png' = @(256, 208, 208) }
# A PNG's width and height from its IHDR (bytes 16..23, big-endian); $null when it is not a PNG.
function Get-PngSize([string]$Path) {
    $b = New-Object byte[] 24
    $fs = [IO.File]::OpenRead($Path)
    try { $n = $fs.Read($b, 0, 24) } finally { $fs.Dispose() }
    if ($n -ne 24 -or $b[0] -ne 0x89 -or $b[1] -ne 0x50 -or $b[2] -ne 0x4E -or $b[3] -ne 0x47 -or $b[12] -ne 0x49 -or $b[13] -ne 0x48 -or $b[14] -ne 0x44 -or $b[15] -ne 0x52) { return $null }
    $w = ([int]$b[16] -shl 24) -bor ([int]$b[17] -shl 16) -bor ([int]$b[18] -shl 8) -bor [int]$b[19]
    $h = ([int]$b[20] -shl 24) -bor ([int]$b[21] -shl 16) -bor ([int]$b[22] -shl 8) -bor [int]$b[23]
    return @($w, $h)
}
# What keeps a pack from the zip: each file missing, not a PNG, or of a size the mod refuses ("" none).
function Get-ArtProblems([string]$Dir, [string[]]$Files, [hashtable]$Sizes) {
    $p = New-Object System.Collections.Generic.List[string]
    foreach ($f in $Files) {
        $path = Join-Path $Dir $f
        if (-not (Test-Path -LiteralPath $path)) { $p.Add("$f missing"); continue }
        try { $sz = Get-PngSize $path } catch { $p.Add(("{0} not readable ({1})" -f $f, $_.Exception.Message)); continue }   # (review N-R4: a locked file costs its own pack only)
        $r = $Sizes[$f]
        if ($null -eq $sz) { $p.Add("$f is not a PNG"); continue }
        if ($sz[0] -ne $r[0] -or $sz[1] -lt $r[1] -or $sz[1] -gt $r[2]) {
            $want = if ($r[1] -eq $r[2]) { "$($r[0])x$($r[1])" } else { "$($r[0])x$($r[1])..$($r[2])" }
            $p.Add(("{0} is {1}x{2}, not {3}" -f $f, $sz[0], $sz[1], $want))
        }
    }
    return $p.ToArray()
}
Write-Host ''
if ($NoArt) {
    Write-Host 'Target art zip: skipped (-NoArt).'
} else {
    try {
        $artSrc = $ArtDir
        $barSrc = $BarArtDir
        if (-not $artSrc -or -not $barSrc) {
            $g = Find-FfxvrGame
            $gFh = if ($g) { (Find-FfxvrFh $g).Dir } else { $null }   # (Fahrenheit's folder: tools\paths.ps1; a wrong override: the art is not found there, a note)
            if ($gFh) {
                if (-not $artSrc) { $artSrc = [IO.Path]::Combine($gFh, 'mods', $modId, 'art', 'targets') }
                if (-not $barSrc) { $barSrc = [IO.Path]::Combine($gFh, 'mods', $modId, 'art', 'odbar') }
            }
        }
        $missing = @()
        if ($artSrc) { $missing = @(Get-ArtProblems $artSrc $artFiles $artSizes) }
        $barMissing = @()
        if ($barSrc) { $barMissing = @(Get-ArtProblems $barSrc $barFiles $barSizes) }
        $haveTargets = [bool]$artSrc -and $missing.Count -eq 0
        $haveBar = [bool]$barSrc -and $barMissing.Count -eq 0
        if (-not $artSrc) {
            Write-Host 'Target art zip: the Bushido targets left out (no game folder found and no -ArtDir; the mod zip does not need them).'
        } elseif (-not $haveTargets) {
            Write-Host ("WARNING: target art zip: the Bushido targets left out (in {0}: {1}; the mod would refuse them; the mod zip does not need them)." -f $artSrc, ($missing -join ', '))
        }
        if (-not $barSrc) {
            Write-Host 'Target art zip: the overdrive bar left out (no game folder found and no -BarArtDir; the mod zip does not need it).'
        } elseif (-not $haveBar) {
            Write-Host ("WARNING: target art zip: the overdrive bar left out (in {0}: {1}; the mod would refuse it; cut it again with tools\target-art\bar_art.py; the mod zip does not need it)." -f $barSrc, ($barMissing -join ', '))
        }
        if (-not $haveTargets -and -not $haveBar) {
            Write-Host 'Target art zip: skipped (no complete pack; the mod zip does not need it).'
        } else {
            $artName  = "ffxvr-target-art-$label"
            $artStage = Join-Path $OutDir '_stage_art'
            if (Test-Path -LiteralPath $artStage) { Remove-Item -LiteralPath $artStage -Recurse -Force }
            if ($haveTargets) {
                $artTo = [IO.Path]::Combine($artStage, $name, 'mod', $modId, 'art', 'targets')   # the mod zip's layout (install-mod copies it)
                New-Item -ItemType Directory -Force -Path $artTo | Out-Null
                foreach ($f in $artFiles) { Copy-Item -LiteralPath (Join-Path $artSrc $f) -Destination $artTo -Force }
                $artArrow = Join-Path $artSrc 'arrow.png'   # optional: the pack's own arrow (without it the mod draws its procedural arrow)
                if (Test-Path -LiteralPath $artArrow) {
                    $as = $null; try { $as = Get-PngSize $artArrow } catch { }   # (unreadable: left out alone, as an odd size)
                    if ($null -ne $as -and $as[0] -eq 1024 -and $as[1] -eq 1024) { Copy-Item -LiteralPath $artArrow -Destination $artTo -Force }
                    else { Write-Host 'Target art zip: arrow.png left out (not a 1024 x 1024 PNG: the mod would draw its own arrow).' }
                }
                [IO.File]::WriteAllText((Join-Path $artTo 'ART-NOTICE.txt'), $artNotice + "`r`n", (New-Object Text.UTF8Encoding $false))
            }
            if ($haveBar) {
                $barTo = [IO.Path]::Combine($artStage, $name, 'mod', $modId, 'art', 'odbar')   # the same layout (install-mod copies it)
                New-Item -ItemType Directory -Force -Path $barTo | Out-Null
                foreach ($f in $barFiles) { Copy-Item -LiteralPath (Join-Path $barSrc $f) -Destination $barTo -Force }
                [IO.File]::WriteAllText((Join-Path $barTo 'ART-NOTICE.txt'), $barNotice + "`r`n", (New-Object Text.UTF8Encoding $false))
            }
            $artZip = Join-Path $OutDir "$artName.zip"
            if (Test-Path -LiteralPath $artZip) { Remove-Item -LiteralPath $artZip -Force }
            [IO.Compression.ZipFile]::CreateFromDirectory($artStage, $artZip, [IO.Compression.CompressionLevel]::Optimal, $false)
            Remove-Item -LiteralPath $artStage -Recurse -Force
            $artHash = (Get-FileHash $artZip -Algorithm SHA256).Hash.ToLower()
            Set-Content -Path "$artZip.sha256" -Value "$artHash  $artName.zip" -Encoding ascii
            Write-Host "Target art zip (optional, a separate download): $artZip"
            Write-Host ('  {0:N0} KB   sha256 {1}   the Bushido targets: {2}   the overdrive bar: {3}' -f ((Get-Item $artZip).Length / 1KB), $artHash, $(if ($haveTargets) { $artSrc } else { 'left out' }), $(if ($haveBar) { $barSrc } else { 'left out' }))
            $za = [IO.Compression.ZipFile]::OpenRead($artZip)
            try { $za.Entries | Sort-Object FullName | ForEach-Object { Write-Host ('  {0,10:N0}  {1}' -f $_.Length, $_.FullName) } }
            finally { $za.Dispose() }
            Write-Host '  AI-generated art: tick the AI disclosure where it is hosted (docs\release.md).'
        }
    } catch {
        Write-Host "Target art zip: skipped ($($_.Exception.Message)); the mod zip is made."
    }
}
