# publish-release.ps1
#
# Makes and publishes a release in one go, asking before anything that can't be taken back (docs\release.md section 7):
#
#   1. checks: a clean, committed tree on master, up to date with GitHub; the version (src\managed\ffxvr.csproj <Version>)
#      has no tag yet, here or on GitHub;
#   2. CHANGELOG.md: "## <version> - unreleased" becomes today's date, committed as "Release <version>";
#   3. builds and packs with package-release.ps1 -Version <version> (dist\ffx-vr-<version>.zip and its .sha256, and the art
#      zip when an art pack is on this PC), then checks the zip's contents and its SHA-256;
#   4. asks you to smoke-test the zip (extract it, double-click Install.cmd, Check setup.cmd, Play.cmd);
#   5. writes the release notes (dist\release-notes-<version>.md: .github\release-template.md filled in with the CHANGELOG
#      entry, its known issues and the SHA-256 values);
#   6. asks once more, then tags v<version>, pushes master and the tag, and publishes the GitHub release (a pre-release for
#      an -alpha / -beta version) with the zips attached:
#        - with the GitHub CLI (gh, signed in: winget install GitHub.cli, then gh auth login), all of it from here;
#        - without it, it opens GitHub's new-release page for the tag, copies the notes to the clipboard and opens dist\
#          in Explorer: paste the notes, drag the files in, tick nothing else, Publish.
#
# Usage, from the repository folder (or double-click tools\Publish-Release.cmd):
#   powershell -ExecutionPolicy Bypass -File .\tools\publish-release.ps1
#   ... -DryRun      everything up to the notes, nothing committed, tagged, pushed or published
#   ... -SkipBuild   pack the existing build (package-release.ps1 refuses if a source file is newer than the DLLs)
#   ... -NoArt       no art zip
# A run that stops (a failed check, "no" at a question) can simply be run again: a CHANGELOG already dated is kept.

param(
    [string]$Version = '',
    [switch]$DryRun,
    [switch]$SkipBuild,
    [switch]$NoArt
)

# Native tools (git, gh) write progress to stderr: under 'Stop' Windows PowerShell 5.1 turns that into errors when it is
# redirected. Every native call below checks $LASTEXITCODE instead.
$ErrorActionPreference = 'Continue'
$repo = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $repo

function Step($text) { Write-Host ''; Write-Host "== $text" -ForegroundColor Cyan }
function Ok($text)   { Write-Host "   OK    $text" -ForegroundColor Green }
function Note($text) { Write-Host "   $text" }
function Stop-Here($text) {
    Write-Host ''
    Write-Host "STOPPED: $text" -ForegroundColor Red
    Write-Host 'Nothing was pushed or published. Fix it and run this again.'
    exit 1
}
function Ask($question) {
    $a = Read-Host "$question [y/N]"
    return ($a -match '^(y|yes)$')
}
function Git-Out {   # stdout of a git call, $null when it fails
    $out = & git @args
    if ($LASTEXITCODE -ne 0) { return $null }
    return $out
}

if ($DryRun) { Write-Host 'DRY RUN: nothing will be committed, tagged, pushed or published.' -ForegroundColor Yellow }

# --- 1. checks -------------------------------------------------------------------------------------------------------------
Step 'Checks'
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Stop-Here 'git is not installed or not on PATH.' }
if ($null -eq (Git-Out rev-parse --show-toplevel)) { Stop-Here "$repo is not a git repository." }

$branch = Git-Out rev-parse --abbrev-ref HEAD
if ($branch -ne 'master') { Stop-Here "you are on branch '$branch'. Releases are made from master: git checkout master" }
Ok 'on master'

$dirty = @(Git-Out status --porcelain)
if ($dirty.Count -gt 0 -and $dirty[0]) {
    Write-Host '   Uncommitted changes:'
    $dirty | Select-Object -First 20 | ForEach-Object { Write-Host "     $_" }
    Stop-Here 'commit (or set aside) these changes first: a release is made from committed files only.'
}
Ok 'nothing uncommitted'

$originUrl = Git-Out remote get-url origin
if (-not $originUrl) { Stop-Here "no 'origin' remote." }
$m = [regex]::Match([string]$originUrl, 'github\.com[:/]+([^/]+)/([^/]+?)(\.git)?/?$')
if (-not $m.Success) { Stop-Here "origin is not a GitHub repository: $originUrl" }
$ghOwner = $m.Groups[1].Value; $ghRepo = $m.Groups[2].Value
Ok "GitHub repository $ghOwner/$ghRepo"

Note 'Asking GitHub for the latest master and tags...'
& git fetch --quiet --tags origin
if ($LASTEXITCODE -ne 0) { Stop-Here 'git fetch from GitHub failed (offline, or not signed in to GitHub for git).' }
$behind = Git-Out rev-list --count HEAD..origin/master
if ($behind -and [int]$behind -gt 0) { Stop-Here "GitHub's master has $behind commit(s) you don't have: git pull, check, then run this again." }
Ok 'up to date with GitHub'

$csproj = Join-Path $repo 'src\managed\ffxvr.csproj'
$vm = [regex]::Match([IO.File]::ReadAllText($csproj), '<Version>\s*([^<\s]+)\s*</Version>')
if (-not $vm.Success) { Stop-Here "no <Version> in $csproj" }
$projVersion = $vm.Groups[1].Value
if ($Version -and $Version -ne $projVersion) { Stop-Here "-Version $Version is not the csproj's <Version> $projVersion. Change the csproj (and the CHANGELOG), commit, then run this again." }
$Version = $projVersion
$tag = "v$Version"
$pre = $Version.Contains('-')
Ok "version $Version (tag $tag$(if ($pre) { ', a pre-release' }))"

if (Git-Out rev-parse -q --verify "refs/tags/$tag") { Stop-Here "the tag $tag already exists here. A published version is never re-used: raise <Version> in the csproj." }
$remoteTag = Git-Out ls-remote --tags origin "refs/tags/$tag"
if ($remoteTag) { Stop-Here "the tag $tag already exists on GitHub. Raise <Version> in the csproj." }
Ok "no tag $tag yet"

# --- 2. CHANGELOG date ------------------------------------------------------------------------------------------------------
Step 'CHANGELOG'
$clPath = Join-Path $repo 'CHANGELOG.md'
$cl = [IO.File]::ReadAllText($clPath)
$verRx = [regex]::Escape($Version)
$headUnrel = [regex]::Match($cl, "(?m)^## $verRx - unreleased[ \t]*\r?$")
$headAny = [regex]::Match($cl, "(?m)^## $verRx - (.+?)[ \t]*\r?$")
if ($headUnrel.Success) {
    $date = (Get-Date).ToString('d MMMM yyyy', [Globalization.CultureInfo]::InvariantCulture)
    if ($DryRun) {
        Note "would date the entry: '## $Version - $date' and commit it as 'Release $Version'"
    } else {
        $line = $headUnrel.Value
        $newLine = $line -replace 'unreleased', $date
        $cl = $cl.Substring(0, $headUnrel.Index) + $newLine + $cl.Substring($headUnrel.Index + $headUnrel.Length)
        [IO.File]::WriteAllText($clPath, $cl, (New-Object Text.UTF8Encoding($false)))
        & git add -- CHANGELOG.md
        & git commit --quiet -m "Release $Version" -m "CHANGELOG: $Version dated $date."
        if ($LASTEXITCODE -ne 0) { Stop-Here 'git commit of the CHANGELOG failed.' }
        Ok "dated '$Version - $date' and committed ($(Git-Out rev-parse --short HEAD))"
    }
} elseif ($headAny.Success) {
    Ok "already dated: '$($headAny.Value.Trim())'"
} else {
    Stop-Here "CHANGELOG.md has no '## $Version - ...' entry. Write it (for players), commit, then run this again."
}

# --- 3. build and pack ------------------------------------------------------------------------------------------------------
Step "Build and pack ($Version)"
$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (-not (Test-Path -LiteralPath $ps)) { $ps = 'powershell.exe' }
$pkgArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot 'package-release.ps1'), '-Version', $Version)
if ($SkipBuild) { $pkgArgs += '-SkipBuild' }
if ($NoArt) { $pkgArgs += '-NoArt' }
& $ps @pkgArgs
if ($LASTEXITCODE -ne 0) { Stop-Here "package-release.ps1 failed (exit $LASTEXITCODE): read its output above." }

$dist = Join-Path $repo 'dist'
$zip = Join-Path $dist "ffx-vr-$Version.zip"
$artZip = Join-Path $dist "ffxvr-target-art-$Version.zip"
if (-not (Test-Path -LiteralPath $zip)) { Stop-Here "$zip was not made." }

function Check-Sha($file) {
    $sumFile = "$file.sha256"
    if (-not (Test-Path -LiteralPath $sumFile)) { Stop-Here "$sumFile is missing." }
    $want = ((Get-Content -LiteralPath $sumFile -TotalCount 1) -split '\s+')[0].ToLowerInvariant()
    $have = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($want -ne $have) { Stop-Here "$(Split-Path -Leaf $file): its .sha256 says $want, the file is $have." }
    return $have
}
$zipHash = Check-Sha $zip
Ok "$(Split-Path -Leaf $zip)  sha256 $zipHash"

Add-Type -AssemblyName System.IO.Compression.FileSystem
$za = [IO.Compression.ZipFile]::OpenRead($zip)
try { $names = @($za.Entries | ForEach-Object { $_.FullName.Replace('\', '/') }) } finally { $za.Dispose() }
$root = "ffx-vr-$Version/"
$need = @('Install.cmd', 'Check setup.cmd', 'Play.cmd', 'README.md', 'TESTING.md', 'LICENSE', 'THIRD-PARTY-NOTICES',
          'mod/ffxvr/ffxvr.dll', 'mod/ffxvr/ffxvr_native.dll', 'mod/ffxvr/openxr_loader.dll', 'mod/ffxvr/ffxvr.manifest.json',
          'tools/install-mod.ps1', 'tools/check-setup.ps1', 'tools/run-ffx.ps1', 'tools/paths.ps1')
$missing = @($need | Where-Object { $names -notcontains ($root + $_) })
if ($missing.Count -gt 0) { Stop-Here "the zip is missing: $($missing -join ', ')" }
$bad = @($names | Where-Object { $_ -match '/art/' -or $_ -match '\.(pdb|ini|log|dmp)$' -or $_ -match 'paths\.local\.ps1$' })
if ($bad.Count -gt 0) { Stop-Here "the zip holds files that must not ship: $($bad -join ', ')" }
Ok "zip contents ($($names.Count) entries; the launchers, the mod, the tools; no art, settings or logs)"

$haveArt = (-not $NoArt) -and (Test-Path -LiteralPath $artZip)
$artHash = ''
if ($haveArt) { $artHash = Check-Sha $artZip; Ok "$(Split-Path -Leaf $artZip)  sha256 $artHash" }
else { Note 'no art zip (none made): the notes leave its paragraph out' }

# --- 4. smoke test ----------------------------------------------------------------------------------------------------------
Step 'Smoke test the zip'
Note "Before publishing, try the zip the way a tester will (docs\release.md section 7, step 5):"
Note "  1. Move your own <game>\fahrenheit\mods\ffxvr folder aside."
Note "  2. Extract dist\ffx-vr-$Version.zip somewhere else, double-click Install.cmd, then Check setup.cmd, then Play.cmd."
Note "  3. Put your own mod folder back (or run Install.cmd over it)."
Note "If something needs a fix: answer no, fix it, commit, and run this again."
if (-not $DryRun) { Start-Process explorer.exe -ArgumentList "/select,`"$zip`"" | Out-Null }
if (-not (Ask "Has the zip passed?")) { Stop-Here 'the zip has not been confirmed.' }

# --- 5. release notes -------------------------------------------------------------------------------------------------------
Step 'Release notes'
$tpl = [IO.File]::ReadAllText((Join-Path $repo '.github\release-template.md'))
$tpl = [regex]::Replace($tpl, '(?s)^\s*<!--.*?-->\s*', '')
$cl = [IO.File]::ReadAllText($clPath)
$sec = [regex]::Match($cl, "(?ms)^## $verRx - [^\r\n]*\r?\n(.*?)(?=^## |\z)")
if (-not $sec.Success) { Stop-Here "can't read the CHANGELOG entry for $Version." }
$body = $sec.Groups[1].Value
$known = ''
$km = [regex]::Match($body, '(?ms)^### Known issues[ \t]*\r?\n(.*)\z')
if ($km.Success) { $known = $km.Groups[1].Value.Trim(); $body = $body.Substring(0, $km.Index) }
$body = [regex]::Replace($body.Trim(), '(?m)^### ', '#### ')   # its sections sit under the template's "### Changes"
if (-not $known) { $known = 'None new; see the README.' }
$notes = $tpl.Replace('[paste from ffx-vr-X.Y.Z.zip.sha256]', $zipHash)
if ($haveArt) {
    $notes = $notes.Replace('[paste from ffxvr-target-art-X.Y.Z.zip.sha256]', $artHash)
} else {
    $notes = [regex]::Replace($notes, '(?ms)^\*\*Optional download: `ffxvr-target-art-X\.Y\.Z\.zip`\*\*.*?^SHA-256: `\[paste from ffxvr-target-art-X\.Y\.Z\.zip\.sha256\]`[ \t]*\r?\n(\r?\n)?', '')
}
$notes = $notes.Replace('[the CHANGELOG entry]', $body).Replace('[from the CHANGELOG / README]', $known).Replace('X.Y.Z', $Version)
if ($notes -match '\[paste from|\[the CHANGELOG|\[from the CHANGELOG') { Stop-Here 'a placeholder in .github\release-template.md was not filled in.' }
$notesFile = Join-Path $dist "release-notes-$Version.md"
[IO.File]::WriteAllText($notesFile, $notes, (New-Object Text.UTF8Encoding($false)))
Ok "written: dist\release-notes-$Version.md (read it before you publish)"

$assets = @($zip, "$zip.sha256")
if ($haveArt) { $assets += @($artZip, "$artZip.sha256") }
$title = "FFX VR $Version"

if ($DryRun) {
    Step 'Dry run: stopping here'
    Note "A real run would now tag $tag, push master and the tag, and publish '$title'$(if ($pre) { ' as a pre-release' }) with:"
    $assets | ForEach-Object { Note "  $(Split-Path -Leaf $_)" }
    exit 0
}

# --- 6. tag, push, publish --------------------------------------------------------------------------------------------------
Step 'Publish'
Note "This will tag $tag on $(Git-Out rev-parse --short HEAD), push master and the tag to GitHub, and publish"
Note "'$title'$(if ($pre) { ' as a pre-release' }) with $($assets.Count) files. A published release is public at once."
if (-not (Ask "Publish $Version now?")) { Stop-Here 'not published (your answer).' }

& git tag -a $tag -m $title
if ($LASTEXITCODE -ne 0) { Stop-Here "git tag $tag failed." }
& git push origin master
if ($LASTEXITCODE -ne 0) { Stop-Here "git push origin master failed. The tag $tag exists only here: run this again once pushing works (or delete it: git tag -d $tag)." }
& git push origin $tag
if ($LASTEXITCODE -ne 0) { Stop-Here "git push of $tag failed. master is pushed; push the tag by hand: git push origin $tag" }
Ok "pushed master and $tag"

$gh = Get-Command gh -ErrorAction SilentlyContinue
$ghReady = $false
if ($gh) { & gh auth status --hostname github.com *> $null; $ghReady = ($LASTEXITCODE -eq 0) }
if ($ghReady) {
    $ghArgs = @('release', 'create', $tag) + $assets + @('--repo', "$ghOwner/$ghRepo", '--title', $title, '--notes-file', $notesFile, '--verify-tag')
    if ($pre) { $ghArgs += '--prerelease' }
    & gh @ghArgs
    if ($LASTEXITCODE -ne 0) { Stop-Here "gh release create failed. The tag is pushed: make the release on GitHub by hand (https://github.com/$ghOwner/$ghRepo/releases/new?tag=$tag), notes in dist\release-notes-$Version.md." }
    $relUrl = (& gh release view $tag --repo "$ghOwner/$ghRepo" --json url --jq .url)
    Ok "published: $relUrl"
} else {
    if ($gh) { Note 'The GitHub CLI is installed but not signed in (gh auth login): finishing on the website instead.' }
    else { Note 'No GitHub CLI (for one-step publishing next time: winget install GitHub.cli, then gh auth login).' }
    Set-Clipboard -Value $notes
    $newUrl = "https://github.com/$ghOwner/$ghRepo/releases/new?tag=$tag&title=$([uri]::EscapeDataString($title))$(if ($pre) { '&prerelease=1' })"
    Start-Process $newUrl | Out-Null
    Start-Process explorer.exe -ArgumentList "/select,`"$zip`"" | Out-Null
    Write-Host ''
    Note 'Finish on the GitHub page that just opened (the tag and title are filled in):'
    Note '  1. Click in the description box and paste (Ctrl+V): the release notes are on the clipboard.'
    Note "  2. Drag these files from the Explorer window onto the page: $(($assets | ForEach-Object { Split-Path -Leaf $_ }) -join ', ')."
    if ($pre) { Note '  3. Check that "Set as a pre-release" is ticked.' }
    Note "  $(if ($pre) { '4' } else { '3' }). Click Publish release."
}

Write-Host ''
Write-Host "Done: $title." -ForegroundColor Green
Note 'Reply on the GitHub issues so the testers know (ask them for the output of Check setup.cmd).'
Note 'For development, put your own logging back if you changed it: tools\set-logging.ps1 -Profile Dev'
