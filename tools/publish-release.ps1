# publish-release.ps1
#
# Makes and publishes a release in one go, asking before anything that can't be taken back (docs\release.md section 7):
#
#   1. checks: a clean, committed tree on master, up to date with GitHub; the version (src\managed\ffxvr.csproj <Version>)
#      not tagged yet, or tagged on this very commit by an earlier run that stopped (then this run carries on from there);
#   2. CHANGELOG.md: "## <version> - unreleased" becomes today's date, committed as "Release <version>";
#   3. builds and packs with package-release.ps1 -Version <version> (dist\ffx-vr-<version>.zip and its .sha256,
#      dist\ffxvr.zip and its .sha256 for Fahrenheit's mod manager, and the art zip when an art pack is on this PC; this
#      version's old outputs in dist\ are removed first), then checks the zips' contents and their SHA-256;
#   4. asks you to smoke-test the zip (docs\release.md section 7, step 5);
#   5. writes the release notes (dist\release-notes-<version>.md: .github\release-template.md filled in with the CHANGELOG
#      entry, its known issues, the art packs and the SHA-256 values);
#   6. asks once more, then tags the packed commit v<version>, pushes master and the tag together (both or neither), and
#      publishes the GitHub release (a pre-release for an -alpha / -beta version) with the zips attached:
#        - with the GitHub CLI (gh, signed in: winget install GitHub.cli, then gh auth login), all of it from here;
#        - without it, it opens GitHub's new-release page for the tag, copies the notes to the clipboard and opens Explorer
#          at the zip: paste the notes, drag the files in, Publish.
#
# Usage, from the repository folder (or double-click tools\Publish-Release.cmd):
#   powershell -ExecutionPolicy Bypass -File .\tools\publish-release.ps1
#   ... -DryRun      everything up to the notes; nothing committed, tagged, pushed or published
#   ... -SkipBuild   pack the existing build (package-release.ps1 refuses if a source file is newer than the DLLs)
#   ... -NoArt       no art zip
# You still set <Version>, write the CHANGELOG entry, do section 7 step 2's checks and build and try the build first.
# A run that stops can be run again: a dated CHANGELOG is kept, and a tag this script made on the same commit is reused.

param(
    [string]$Version = '',
    [switch]$DryRun,
    [switch]$SkipBuild,
    [switch]$NoArt
)

# Native tools (git, gh) write progress to stderr: under 'Stop' Windows PowerShell 5.1 turns that into errors when it is
# redirected. Every native call below checks $LASTEXITCODE instead; the trap stops on anything else that goes wrong.
$ErrorActionPreference = 'Continue'
$script:pushed = $false
$repo = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $repo

function Step($text) { Write-Host ''; Write-Host "== $text" -ForegroundColor Cyan }
function Ok($text)   { Write-Host "   OK    $text" -ForegroundColor Green }
function Note($text) { Write-Host "   $text" }
function Stop-Here($text) {
    Write-Host ''
    Write-Host "STOPPED: $text" -ForegroundColor Red
    if (-not $script:pushed) { Write-Host 'Nothing was pushed or published. Fix it and run this again.' }
    exit 1
}
trap { Stop-Here "unexpected error: $($_.Exception.Message)" }
function Ask($question) {
    $a = Read-Host "$question [y/N]"
    return ([string]$a).Trim() -match '^(y|yes)$'
}
function Git-Out {   # stdout of a git call, $null when it fails
    $out = & git @args
    if ($LASTEXITCODE -ne 0) { return $null }
    return $out
}
function Head-Commit { return [string](Git-Out rev-parse HEAD) }

if ($DryRun) { Write-Host 'DRY RUN: nothing will be committed, tagged, pushed or published.' -ForegroundColor Yellow }

# --- 1. checks -------------------------------------------------------------------------------------------------------------
Step 'Checks'
if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Stop-Here 'git is not installed or not on PATH.' }
if ($null -eq (Git-Out rev-parse --show-toplevel)) { Stop-Here "$repo is not a git repository." }

function Check-Clean {
    $branch = Git-Out rev-parse --abbrev-ref HEAD
    if ($branch -ne 'master') { Stop-Here "you are on branch '$branch'. Releases are made from master: git checkout master" }
    $dirty = @(Git-Out status --porcelain | Where-Object { $_ })
    if ($dirty.Count -gt 0) {
        Write-Host '   Uncommitted changes:'
        $dirty | Select-Object -First 20 | ForEach-Object { Write-Host "     $_" }
        Stop-Here 'commit (or set aside) these changes first: a release is made from committed files only.'
    }
}
Check-Clean
Ok 'on master, nothing uncommitted'

$originUrl = Git-Out remote get-url origin
if (-not $originUrl) { Stop-Here "no 'origin' remote." }
$m = [regex]::Match([string]$originUrl, 'github\.com[:/]+([^/]+)/([^/]+?)(\.git)?/?$')
if (-not $m.Success) { Stop-Here "origin is not a GitHub repository: $originUrl" }
$ghOwner = $m.Groups[1].Value; $ghRepo = $m.Groups[2].Value
Ok "GitHub repository $ghOwner/$ghRepo"

Note 'Asking GitHub for the latest master...'
& git fetch --quiet --no-tags origin master
if ($LASTEXITCODE -ne 0) { Stop-Here 'git fetch of master from GitHub failed (offline, no master on GitHub, or not signed in to GitHub for git).' }
if ($null -eq (Git-Out rev-parse -q --verify refs/remotes/origin/master)) { Stop-Here "GitHub's master could not be read after the fetch." }
$behind = Git-Out rev-list --count HEAD..origin/master
if ($null -eq $behind) { Stop-Here 'could not compare with GitHub''s master.' }
if ([int]$behind -gt 0) { Stop-Here "GitHub's master has $behind commit(s) you don't have: git pull, check, then run this again." }
Ok 'up to date with GitHub'

$csproj = Join-Path $repo 'src\managed\ffxvr.csproj'
$vm = [regex]::Match([IO.File]::ReadAllText($csproj), '<Version>\s*([^<\s]+)\s*</Version>')
if (-not $vm.Success) { Stop-Here "no <Version> in $csproj" }
$projVersion = $vm.Groups[1].Value
if ($Version -and $Version -ne $projVersion) { Stop-Here "-Version $Version is not the csproj's <Version> $projVersion. Change the csproj (and the CHANGELOG), commit, then run this again." }
$Version = $projVersion
if (-not $Version) { Stop-Here 'the version is empty.' }
$tag = "v$Version"
$pre = $Version.Contains('-')
Ok "version $Version (tag $tag$(if ($pre) { ', a pre-release' }))"

# The tag: unused, or (an earlier run that stopped after tagging) on HEAD here and/or on GitHub: then carry on from there.
$head = Head-Commit
$localTag = [string](Git-Out rev-parse -q --verify "refs/tags/$tag^{commit}")
$remoteLines = @(Git-Out ls-remote --tags origin "refs/tags/$tag" "refs/tags/$tag^{}" | Where-Object { $_ })
$remoteTag = ''
foreach ($l in $remoteLines) { $p = $l -split '\s+'; if ($p[1] -eq "refs/tags/$tag^{}" -or -not $remoteTag) { $remoteTag = $p[0] } }
$resume = $false
if ($remoteTag) {
    if ($remoteTag -ne $head) { Stop-Here "the tag $tag is already on GitHub, on another commit: that version is taken. Raise <Version> in the csproj." }
    $resume = $true
    $script:pushed = $true   # the tag is public; only the GitHub release may be missing
    Ok "$tag is already on GitHub, on this commit: carrying on with the release"
} elseif ($localTag) {
    if ($localTag -ne $head) { Stop-Here "the tag $tag exists here on another commit and was never pushed. If it is left over from a stopped run, delete it (git tag -d $tag) and run this again." }
    $resume = $true
    Ok "$tag is already here on this commit (an earlier run stopped before pushing): carrying on"
} else {
    Ok "no tag $tag yet"
}

# --- 2. CHANGELOG date ------------------------------------------------------------------------------------------------------
Step 'CHANGELOG'
$clPath = Join-Path $repo 'CHANGELOG.md'
$cl = [IO.File]::ReadAllText($clPath)
$verRx = [regex]::Escape($Version)
$headUnrel = [regex]::Match($cl, "(?m)^## $verRx - unreleased[ \t]*\r?$")
$headDated = [regex]::Match($cl, "(?m)^## $verRx - (\d{1,2} [A-Z][a-z]+ \d{4})[ \t]*\r?$")
if ($headUnrel.Success) {
    if ($resume) { Stop-Here "the CHANGELOG entry is still 'unreleased', but $tag already exists: date it, or delete the unpushed tag (git tag -d $tag)." }
    $date = (Get-Date).ToString('d MMMM yyyy', [Globalization.CultureInfo]::InvariantCulture)
    if ($DryRun) {
        Note "would date the entry '## $Version - $date' and commit it as 'Release $Version'"
    } else {
        $newLine = $headUnrel.Value -replace 'unreleased', $date
        $cl = $cl.Substring(0, $headUnrel.Index) + $newLine + $cl.Substring($headUnrel.Index + $headUnrel.Length)
        [IO.File]::WriteAllText($clPath, $cl, (New-Object Text.UTF8Encoding($false)))
        & git add -- CHANGELOG.md
        & git commit --quiet -m "Release $Version" -m "CHANGELOG: $Version dated $date."
        if ($LASTEXITCODE -ne 0) { Stop-Here 'the commit of the dated CHANGELOG failed. CHANGELOG.md is dated but not committed: commit it yourself, or undo it with: git checkout -- CHANGELOG.md' }
        Ok "dated '$Version - $date' and committed ($(Git-Out rev-parse --short HEAD))"
    }
} elseif ($headDated.Success) {
    Ok "already dated: '$($headDated.Value.Trim())' (kept; edit and commit it first if you want another date)"
} else {
    Stop-Here "CHANGELOG.md has no '## $Version - unreleased' (or '## $Version - <d Month yyyy>') entry. Write it (for players), commit, then run this again."
}
$relCommit = Head-Commit   # the commit that is packed, tagged and pushed

# --- 3. build and pack ------------------------------------------------------------------------------------------------------
Step "Build and pack ($Version)"
$dist = Join-Path $repo 'dist'
$zip = Join-Path $dist "ffx-vr-$Version.zip"
$artZip = Join-Path $dist "ffxvr-target-art-$Version.zip"
$mmZip = Join-Path $dist 'ffxvr.zip'   # for Fahrenheit's mod manager (its distribution guide's {MOD_ID}.zip; package-release)
$notesFile = Join-Path $dist "release-notes-$Version.md"
foreach ($old in @($zip, "$zip.sha256", $mmZip, "$mmZip.sha256", $artZip, "$artZip.sha256", $notesFile)) {   # this version's outputs from an earlier run
    if (Test-Path -LiteralPath $old -PathType Leaf) { Remove-Item -LiteralPath $old -Force }
}
$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
if (-not (Test-Path -LiteralPath $ps)) { $ps = 'powershell.exe' }
$pkgArgs = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $PSScriptRoot 'package-release.ps1'), '-Version', $Version)
if ($SkipBuild) { $pkgArgs += '-SkipBuild' }
if ($NoArt) { $pkgArgs += '-NoArt' }
& $ps @pkgArgs
if ($LASTEXITCODE -ne 0) { Stop-Here "package-release.ps1 failed (exit $LASTEXITCODE): read its output above." }
if (-not (Test-Path -LiteralPath $zip)) { Stop-Here "$zip was not made." }

function Check-Sha($file) {
    $sumFile = "$file.sha256"
    if (-not (Test-Path -LiteralPath $sumFile)) { Stop-Here "$sumFile is missing." }
    $want = ((Get-Content -LiteralPath $sumFile -TotalCount 1) -split '\s+')[0].ToLowerInvariant()
    $have = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($want -ne $have) { Stop-Here "$(Split-Path -Leaf $file): its .sha256 says $want, the file is $have." }
    return $have
}
function Zip-Names($file) {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $za = [IO.Compression.ZipFile]::OpenRead($file)
    try { return @($za.Entries | ForEach-Object { $_.FullName.Replace('\', '/') }) } finally { $za.Dispose() }
}
$zipHash = Check-Sha $zip
Ok "$(Split-Path -Leaf $zip)  sha256 $zipHash"

$names = Zip-Names $zip
$root = "ffx-vr-$Version/"
$need = @('Install.cmd', 'Check setup.cmd', 'Play.cmd', 'README.md', 'TESTING.md', 'LICENSE', 'THIRD-PARTY-NOTICES',
          'mod/ffxvr/ffxvr.dll', 'mod/ffxvr/ffxvr.pdb', 'mod/ffxvr/ffxvr_native.dll', 'mod/ffxvr/ffxvr_native.pdb', 'mod/ffxvr/openxr_loader.dll', 'mod/ffxvr/ffxvr.manifest.json',
          'tools/install-mod.ps1', 'tools/check-setup.ps1', 'tools/run-ffx.ps1', 'tools/paths.ps1')
$missing = @($need | Where-Object { $names -notcontains ($root + $_) })
if ($missing.Count -gt 0) { Stop-Here "the zip is missing: $($missing -join ', ')" }
# (Only the two pdbs of ours; no hand pack but the shipped two, no FMV depth: a player's own data lives in Fahrenheit's
# state folder since 0.2.0-alpha.2 and never ships.)
$pdbs = @(($root + 'mod/ffxvr/ffxvr.pdb'), ($root + 'mod/ffxvr/ffxvr_native.pdb'))
$bad = @($names | Where-Object { $_ -match '/art/' -or ($_ -match '\.pdb$' -and $pdbs -notcontains $_) -or $_ -match '\.(ini|log|dmp|fvd)$' -or $_ -match 'paths\.local\.ps1$' -or $_ -match '(^|/)(state/|FFXVR\.FFXVRModule$)' -or
                                 $_ -match '/mod/ffxvr/fmvdepth/' -or ($_ -match '/mod/ffxvr/hands/([^/]+)/' -and @('generic-glove', 'generic') -notcontains $Matches[1]) })
if ($bad.Count -gt 0) { Stop-Here "the zip holds files that must not ship: $($bad -join ', ')" }
Ok "zip contents ($($names.Count) entries: the launchers, the mod (with ffxvr.pdb and ffxvr_native.pdb), the tools; no art, settings, logs or own hands)"

# The mod manager's zip: exactly the mod folder of the player zip, under one ffxvr/ folder (package-release made it).
if (-not (Test-Path -LiteralPath $mmZip)) { Stop-Here "$mmZip was not made." }
$mmHash = Check-Sha $mmZip
$mmNames = @(Zip-Names $mmZip)
$modNames = @($names | Where-Object { $_.StartsWith($root + 'mod/') } | ForEach-Object { $_.Substring(($root + 'mod/').Length) })
$mmOdd = @($mmNames | Where-Object { -not $_.StartsWith('ffxvr/') }) + @(Compare-Object $modNames $mmNames | ForEach-Object { $_.InputObject })
if ($mmNames -notcontains 'ffxvr/ffxvr.manifest.json' -or $mmOdd.Count -gt 0) { Stop-Here "ffxvr.zip is not the player zip's mod\ffxvr\ folder under ffxvr/: $($mmOdd -join ', ')" }
Ok "ffxvr.zip  sha256 $mmHash ($($mmNames.Count) entries under ffxvr/: the mod folder alone, for Fahrenheit's mod manager)"

$haveArt = (-not $NoArt) -and (Test-Path -LiteralPath $artZip)
$artHash = ''; $artPacks = @()
if ($haveArt) {
    $artHash = Check-Sha $artZip
    $artNames = Zip-Names $artZip
    if ($artNames | Where-Object { $_ -match '/art/targets/' }) { $artPacks += 'textured medallions for the Bushido targets' }
    if ($artNames | Where-Object { $_ -match '/art/odbar/' }) { $artPacks += "the overdrive bar art (Tidus's Swordplay bar, Lulu's Fury countdown)" }
    if ($artPacks.Count -eq 0) { Stop-Here "$(Split-Path -Leaf $artZip) has neither art\targets\ nor art\odbar\." }
    Ok "$(Split-Path -Leaf $artZip)  sha256 $artHash ($($artPacks -join '; '))"
} else { Note 'no art zip (none made): the notes leave its paragraph out' }

# --- 4. smoke test ----------------------------------------------------------------------------------------------------------
Step 'Smoke test the zip'
Note 'Before publishing, try the zip the way a tester will (docs\release.md section 7, step 5, has the full list):'
Note '  1. Move your own <game>\fahrenheit\mods\ffxvr folder and <game>\fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule aside'
Note '     (so the install is fresh, with no settings; the old ffxvr.ini is in the mod folder, the settings since 0.2.0-alpha.1 in that file).'
Note "  2. Extract dist\ffx-vr-$Version.zip somewhere else; double-click Install.cmd, then Check setup.cmd, then Play.cmd."
Note '  3. Also start once without the headset; then tools\install-mod.ps1 -Uninstall -Purge.'
Note '  4. Put your own mod folder back (or run Install.cmd over it).'
Note 'If something needs a fix: answer no, fix it, commit, and run this again (the dated CHANGELOG is kept).'
if (-not $DryRun) { Start-Process explorer.exe -ArgumentList "/select,`"$zip`"" | Out-Null }
if (-not (Ask 'Has the zip passed?')) { Stop-Here 'the zip has not been confirmed.' }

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
$body = [regex]::Replace($body, '(?ms)^\*\*Requires\*\*.*?(\r?\n[ \t]*\r?\n|\z)', '')   # the template has its own Requires
$body = [regex]::Replace($body.Trim(), '(?m)^### ', '#### ')                            # its sections sit under "### Changes"
if (-not $known) { $known = 'None new; see the README.' }
$notes = $tpl.Replace('[paste from ffx-vr-X.Y.Z.zip.sha256]', $zipHash).Replace('[paste from ffxvr.zip.sha256]', $mmHash)
if ($haveArt) {
    $notes = $notes.Replace('[paste from ffxvr-target-art-X.Y.Z.zip.sha256]', $artHash).Replace('[art packs]', ($artPacks -join ' and '))
} else {
    $notes = [regex]::Replace($notes, '(?ms)^\*\*Optional download: `ffxvr-target-art-X\.Y\.Z\.zip`\*\*.*?^SHA-256: `\[paste from ffxvr-target-art-X\.Y\.Z\.zip\.sha256\]`[ \t]*\r?\n(\r?\n)?', '')
}
$notes = $notes.Replace('[the CHANGELOG entry]', $body).Replace('[from the CHANGELOG / README]', $known).Replace('X.Y.Z', $Version)
if ($notes -match '\[paste from|\[the CHANGELOG|\[from the CHANGELOG|\[art packs\]') { Stop-Here 'a placeholder in .github\release-template.md was not filled in.' }
if ($notes.Length -lt 500) { Stop-Here 'the release notes came out nearly empty: check .github\release-template.md.' }
[IO.File]::WriteAllText($notesFile, $notes, (New-Object Text.UTF8Encoding($false)))
Ok "written: dist\release-notes-$Version.md (read it before you publish)"

$assets = @($zip, "$zip.sha256", $mmZip, "$mmZip.sha256")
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
Check-Clean
if ((Head-Commit) -ne $relCommit) { Stop-Here "master moved while you tested (it was $relCommit). Run this again to pack and test the new commit." }
$short = Git-Out rev-parse --short $relCommit
Note "This will tag $tag on $short, push master and the tag to GitHub, and publish '$title'$(if ($pre) { ' as a pre-release' })"
Note "with $($assets.Count) files. A published release is public at once."
if (-not (Ask "Publish $Version now?")) { Stop-Here 'not published (your answer).' }

$madeTag = $false
if (-not (Git-Out rev-parse -q --verify "refs/tags/$tag")) {
    & git tag -a $tag $relCommit -m $title
    if ($LASTEXITCODE -ne 0) { Stop-Here "git tag $tag failed." }
    $madeTag = $true
}
if (-not $script:pushed) {
    & git push --atomic origin "refs/heads/master:refs/heads/master" "refs/tags/${tag}:refs/tags/${tag}"
    if ($LASTEXITCODE -ne 0) {
        if ($madeTag) { & git tag -d $tag | Out-Null }
        Stop-Here 'git push to GitHub failed (both master and the tag were refused, so nothing changed there). Run this again once pushing works.'
    }
    $script:pushed = $true
    Ok "pushed master and $tag"
}

$gh = Get-Command gh -ErrorAction SilentlyContinue
$ghReady = $false
if ($gh) { & gh auth status --hostname github.com *> $null; $ghReady = ($LASTEXITCODE -eq 0) }
$newUrl = "https://github.com/$ghOwner/$ghRepo/releases/new?tag=$([uri]::EscapeDataString($tag))&title=$([uri]::EscapeDataString($title))$(if ($pre) { '&prerelease=1' })"
function Finish-OnWebsite($why) {
    Note $why
    Set-Clipboard -Value $notes
    Start-Process $newUrl | Out-Null
    Start-Process explorer.exe -ArgumentList "/select,`"$zip`"" | Out-Null
    Write-Host ''
    Note 'Finish on the GitHub page that just opened (the tag and title are filled in):'
    Note '  1. Click in the description box and paste (Ctrl+V): the release notes are on the clipboard'
    Note "     (also in dist\release-notes-$Version.md)."
    Note "  2. Drag these files from the Explorer window onto the page: $(($assets | ForEach-Object { Split-Path -Leaf $_ }) -join ', ')."
    if ($pre) { Note '  3. Check that "Set as a pre-release" is ticked, then click Publish release.' }
    else { Note '  3. Click Publish release.' }
    Note "If you close the page by mistake, run this again: it carries on from the pushed tag."
    Write-Host ''
    Write-Host "Pushed $tag; finish the release on GitHub." -ForegroundColor Green
    exit 0
}
if (-not $ghReady) {
    if ($gh) { Finish-OnWebsite 'The GitHub CLI is installed but not signed in (gh auth login): finishing on the website instead.' }
    Finish-OnWebsite 'No GitHub CLI (for one-step publishing next time: winget install GitHub.cli, then gh auth login).'
}
& gh release view $tag --repo "$ghOwner/$ghRepo" *> $null
if ($LASTEXITCODE -eq 0) {
    $relUrl = & gh release view $tag --repo "$ghOwner/$ghRepo" --json url --jq .url
    Ok "the GitHub release for $tag already exists: $relUrl (nothing more to do; edit it on GitHub if needed)"
    exit 0
}
$ghArgs = @('release', 'create', $tag) + $assets + @('--repo', "$ghOwner/$ghRepo", '--title', $title, '--notes-file', $notesFile, '--verify-tag')
if ($pre) { $ghArgs += '--prerelease' }
& gh @ghArgs
if ($LASTEXITCODE -ne 0) {
    Finish-OnWebsite "gh release create failed (read its message above; if it left a draft release on GitHub, delete that first)."
}
$relUrl = & gh release view $tag --repo "$ghOwner/$ghRepo" --json url --jq .url
if (-not $relUrl) { $relUrl = "https://github.com/$ghOwner/$ghRepo/releases/tag/$tag" }

Write-Host ''
Write-Host "Done: $title is published at $relUrl" -ForegroundColor Green
Note 'Reply on the GitHub issues so the testers know (ask them for the output of Check setup.cmd).'
Note 'For development, put your own logging back if you changed it: tools\set-logging.ps1 -Profile Dev'
