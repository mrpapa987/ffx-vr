# Making a proper release (notes, started 22 Oct 2026)

What it takes to put this mod on GitHub as a real release - a zip people
can drop into their game - without stepping on anyone's licence or
shipping anything that is not ours to ship. Running notes; tick things off
as they get done.

## 1. What a release is

A GitHub release (tag `vX.Y.Z`) with one zip attached, made by
`tools\package-release.ps1` (22 Oct 2026). The zip is for players, who install without
building anything:

    ffx-vr-<label>/
      Install.cmd, Check setup.cmd, Play.cmd
                                from packaging/ (0.1.0-alpha.2, GitHub #2; written as ASCII with CRLF line ends):
                                double-click launchers for tools/install-mod.ps1, check-setup.ps1 and run-ffx.ps1
                                (powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\..."; pause at
                                the end; a double-clicked .ps1 opens in Notepad)
      Make 3D movies.cmd, Make my hands.cmd
                                the same way (0.2.0-alpha.1), each passing the script's exit code through: tools/
                                convert-fmv-depth.ps1 (it lists what the converter needs, then Y all / P a quick
                                -Preview / N) and tools/import-hands.ps1 (a .obj dropped on it, or asked for, and a pack
                                name, default mine; the keep-it-private warning)
      README.md                 packaging/README-zip.md, version/commit/date filled in (its image links
                                ../docs/img/ rewritten to docs/img/)
      TESTING.md                docs/tester-checklist.md (its image links img/ rewritten to docs/img/): what a
                                tester tries and what to send back
      LICENSE, THIRD-PARTY-NOTICES
      docs/img/
        controls.png, controls-chords.png   the controller diagrams (the .svg sources stay in the repository)
      mod/ffxvr/
        ffxvr.dll, ffxvr.deps.json, ffxvr.runtimeconfig.json, ffxvr.manifest.json
        ffxvr.pdb               (0.2.0-alpha.1) the managed DLL's debug information: Fahrenheit's distribution guide asks
                                for it ("required to properly analyze crashes"); path-mapped, so it names no folder of
                                the PC that built it (below)
        ffxvr_native.dll
        ffxvr_native.pdb        (0.2.0-alpha.2) the native DLL's debug information, for the same reason; built through
                                a drive letter of its own and path-mapped, so it names no folder of the PC that built
                                it (below). Expect several MB (estimated 5 to 20 MB; package-release prints its size)
        openxr_loader.dll       Khronos OpenXR loader, 32-bit (Apache-2.0)
        hands/generic-glove/, hands/generic/   our generic hand packs (hand.json, right.glb; MIT). A fresh install
                                draws generic-glove: VR hands are on by default since 0.1.0-alpha.1
      (and, as its own asset, dist/ffxvr.zip: mod/ffxvr/ alone under ffxvr/, for Fahrenheit's mod manager; below)
      tools/
        install-mod.ps1         from packaging/: checks Fahrenheit (1.0.x or 1.1.x), .NET 11 and the Visual C++
                                Redistributable (x86 and x64), the 32-bit OpenXR runtime and FFX-60fps; offers
                                to install a missing .NET or Visual C++ part with winget (it asks first);
                                installs nothing without Fahrenheit or the x86 parts unless -Force, never
                                into a Fahrenheit older than 1.0.0 (-Force or not), and not while the game or
                                Fahrenheit's mod manager runs; copies mod/ffxvr into
                                <game>\fahrenheit\mods\ffxvr, unblocks the files, adds the loadorder
                                line; never creates, changes or deletes the settings (Fahrenheit's
                                state\global\ffxvr\FFXVR.FFXVRModule, or an old ffxvr.ini the mod has
                                not moved yet) and says where they are; warns about diagnostics left
                                on in them; ends with check-setup.ps1's list; -Uninstall [-Purge],
                                -ResetLogging, -DeleteLogs
        check-setup.ps1         the read-only setup check (Check setup.cmd): PASS / WARN / FAIL with a fix
                                per problem, saved to logs/setup-check-<date>.txt
        paths.ps1               the same game finder the repo uses (env var, paths.local.ps1, Steam), the
                                Fahrenheit finder (env var, paths.local.ps1, <game>\fahrenheit), the .NET and
                                Visual C++ detection
        run-ffx.ps1, game-settings.ps1, desktop-res.ps1, import-steam-saves.ps1,
        export-save-to-steam.ps1, install-texture-pack.ps1,
        set-logging.ps1                                      (they only need paths.ps1;
                                                              desktop-res.ps1 nothing)
        import-hands.ps1, hands/{import-hands,objio,handlib,preview-pack}.py   VR hands: a pack from a player's own model
        convert-fmv-depth.ps1, fmvdepth/{convert,vbf,fvd,depthproc,window,media,vda_model,preview,fvd_stats}.py
                                the FMV depth converter (0.2.0-alpha.1; our code, MIT, copied by name: never
                                tools/fmvdepth/tests or FORMAT.md). It downloads Video-Depth-Anything's code and
                                Small weights (Apache-2.0) and PyTorch on the player's PC at its first run; the
                                depth it writes (<game>\fahrenheit\state\global\ffxvr\fmvdepth\ since 0.2.0-alpha.2)
                                is private and never packed:
                                the package guard fails on any .fvd, preview, video or fmvdepth\ path but exactly
                                these .py files under tools\fmvdepth\

**What the mod reads from its folder at run time** (audited 17 Nov 2026 for 0.1.0-alpha.1, again for 0.2.0-alpha.1's
mod manager zip; everything else is compiled into the two DLLs, the shaders included): `ffxvr_native.dll` and
`openxr_loader.dll` (packed); `ffxvr.pdb` and `ffxvr_native.pdb` are read by a debugger only (packed); `hands\<pack>\hand.json`
and `right.glb` / `left.glb` (the two shipped packs are packed; without them VR hands fall back to boxes); optional and
never packed: `art\targets\*.png` and `art\odbar\*.png` (the separate art zip: distributed content, so it stays with the
mod's files), an old `ffxvr.ini` (from before 0.2.0-alpha.1, until the mod moves it), and from an older install until the
mod moves them: own hand packs under `hands\`, `fmvdepth\`; a developer's `bone_labels.txt` (read there until the mod
saves its own copy in the state folder; never moved). The settings are outside the mod folder
since 0.2.0-alpha.1: `<fahrenheit>\state\global\ffxvr\FFXVR.FFXVRModule`, Fahrenheit's global state file for the module,
written by the mod; the player's own data since 0.2.0-alpha.2, in the same folder: `hands\<pack>\`, `fmvdepth\`,
`bone_labels.txt` (developer). The developer captures go into Fahrenheit's session logs folder (0.2.0-alpha.2). No zip of
ours holds anything of the state folder (`package-release.ps1` fails on a `state\` path or the state file's name).

`<label>` is `-Version` if given, else the csproj `<Version>` plus the short commit
(`-dirty` with uncommitted changes). A `.sha256` file is written next to the zip; `dist/` is
git-ignored. The script builds with `build-mod.ps1 -NoDeploy` (works without the game
installed), takes the managed files from the build folder that has the manifest, and
assembles everything in a fresh staging folder, never from the live mod folder (that has the
ini, logs and captures). `-SkipBuild` packs the existing build but refuses if any source
file is newer than the DLLs.

**No personal paths (0.2.0-alpha.1; the native pdb 0.2.0-alpha.2).** `ffxvr.csproj` maps the repository root to `/_/`
(`PathMap`: the pdb's source file names, the pdb path in the DLL, every `[CallerFilePath]` string) and turns Source Link
off (its table would be keyed by the local path). The native DLL links with `/PDBALTPATH:%_PDB%` (it names only
`ffxvr_native.pdb`). `ffxvr_native.pdb` is an MSVC pdb, which holds more paths than a portable one, written by two tools:

- **The compiler** writes the source and header file names (the line tables, the file checksums), `__FILE__`, and a
  build-info record per object file (its working folder, the compiler's path, the object's own pdb and its command line,
  the include folders among them). `ffxvr_native.vcxproj` passes `/pathmap:<repository root>\=/_/` (VS 2019 16.10 and
  later; the toolset is the installed default, Build Tools 2026 on the owner's PC), and builds the include path from the
  same root.
- **The linker** writes the object files' paths (the module list), and in its own `* Linker *` record its working folder,
  its own path, the pdb's full path and its command line (`/OUT`, `/PDB`, `/IMPLIB`: the `bin\` and `obj\` paths). It has
  no switch to map them. So `build-mod.ps1` builds the native project through a drive letter of its own that names the
  repository's root (`subst W: <repository>`, the first free letter from W: down to J:, for this Windows session only,
  taken away in a `finally` right after MSBuild ends; `/nr:false` so no MSBuild worker stays on it). Every path either tool
  writes then starts with `W:\` or `/_/`. Without a free letter, or when `subst` fails, it builds from the real folder and
  says so in its log; the scan below then stops the package.
- **No manifest** (`<GenerateManifest>false</GenerateManifest>`): a DLL needs none, and embedding one made the linker add
  a module named after a temporary file under the builder's `%TEMP%` (in the user folder).
- **Not `/Brepro`**: it would fix `__DATE__`, which the native build info line shows (`k_build_info`). Not `/d1trimfile`
  (undocumented; `/pathmap` covers what it would).

What `ffxvr_native.pdb` still names, and is meant to: `W:\src\native\...` and `/_/...` (the repository's own layout,
from no particular PC); the Windows SDK and the MSVC toolset under `C:\Program Files (x86)\...` / `C:\Program Files\...`
(the header names, the import and runtime libraries, `link.exe` and `cl.exe`); Microsoft's own build folders for the
static runtime's object files (as in every pdb that links it). What could still name the builder's PC: a Visual Studio
or Windows SDK installed under the user folder; a build from Visual Studio itself (no drive letter: the real folder);
`INCLUDE` / `LIB` set to folders of one's own; a source or header included from outside the repository. The scan catches
each of these that holds the user folder or the repository's folder.

Before zipping, `package-release.ps1` (which builds with `build-mod.ps1 -NoDeploy -Rebuild`, so the native pdb holds
nothing of an earlier build) reads every file of `mod\ffxvr\` as Latin-1 and as UTF-16 at both alignments; an MSVC pdb
also stream by stream, each stream joined up from its blocks (an MSF file keeps a stream in blocks that need not follow
one another, so a path could be split between two of them in the raw file), and a pdb whose streams cannot be read that
way stops the package; a portable pdb's path parts as length-prefixed strings. It prints each DLL's CodeView pdb path,
and for `ffxvr_native.pdb` the folders its paths start with (three levels deep: the builder can see what it names). It
**refuses to package** when a file holds the builder's user folder (`$env:USERPROFILE`), a `\Users\<name>\` path (only
a note for `openxr_loader.dll`, Khronos's prebuilt binary, which is shipped as it is), the repository's folder in one of
our four files (not looked for when the repository is a drive's root), or when one of our DLLs names its pdb by a full
local path. Build again with `build-mod.ps1 -Rebuild` (its log says which drive letter the native build used) if it does.
**Size:** not measured here (no MSVC in the cloud workspace); estimated 5 to 20 MB for `ffxvr_native.pdb` (static runtime,
D3D11 and Windows types, about 37,000 lines of our C++ and headers), a few MB more in each zip after compression. `build-mod.ps1` and
`package-release.ps1` print it.

**The mod manager's zip (0.2.0-alpha.1).** `package-release.ps1` also writes `dist\ffxvr.zip` (+ `.sha256`) for players
who install mods with Fahrenheit's mod manager (*Mods > Install Mod*). Its layout is the one Fahrenheit's distribution
guide gives (`{MOD_ID}.zip` holding one `{MOD_ID}\` folder with the manifest, the deps / runtimeconfig json, the DLL and
the pdb) plus the files of ours the mod needs in its folder: `ffxvr_native.dll` and its pdb, `openxr_loader.dll`, `hands\generic-glove\`
and `hands\generic\`; that is exactly the player zip's `mod\ffxvr\` (the same files, after the same guards). What the
mod reads from its folder is listed below; everything else is compiled into the two DLLs (shaders included) or written by
the mod (its settings, in Fahrenheit's state folder) or made on the player's PC (`fmvdepth\`, own hand packs: in the same
state folder since 0.2.0-alpha.2). Facts from the manager's source (v1.0.0,
`src/modmgr/src/manager.cs`, `install_mod`): it unzips into a temporary folder; when that folder's top holds no file it
takes its first subfolder; it reads the `*.manifest.json` there and copies the folder recursively into
`mods\<manifest Id>\`, overwriting files of the same name and deleting none; it does not write `loadorder` at install (the
player enables the mod, and the manager writes `loadorder` at Play). So the zip has exactly `ffxvr/` at its top, no file
beside it, and nothing a player keeps in the mod folder: **no `ffxvr.ini`** (the mod would move one into the settings of a
player who has none yet), no settings file (the manager never writes Fahrenheit's state folder), no logs, captures, art or `fmvdepth\`; and no Fahrenheit DLL (the guide: never). The script checks the
manifest's `Id`, an allowlist of the files, and the zip's top folder, and fails otherwise.

Nothing the mod needs lies outside its folder, so the manager can install all of it. What a manager user does not get,
and the README says so: `Install.cmd`'s checks and offers (the .NET 11 and Visual C++ runtimes in x86 and x64, the
Fahrenheit version: an alpha cannot load the mod, the 32-bit OpenXR runtime, FFX-60fps), its notes on kept settings and where they are,
and the tools (`Check setup.cmd`, `Play.cmd` with its log collection and session zip, the save import, the hands
importer, the FMV depth converter, `set-logging.ps1`). The optional art zip has no manifest and is not for the manager.
They are told to take the player zip too and run its `Check setup.cmd` (read-only) and `Play.cmd`. Attach `ffxvr.zip` and
its `.sha256` to the release next to the player zip (`publish-release.ps1` does, and checks that it holds exactly the
player zip's mod folder).

**The optional target art zip.** Next to the mod's zip, `package-release.ps1` also makes
`ffxvr-target-art-<label>.zip` (+ `.sha256`) when an art pack is on the packing PC: the Bushido target art (in
`<game>\fahrenheit\mods\ffxvr\art\targets\`, or `-ArtDir <folder>`) and the overdrive bar art (Tidus's Swordplay bar, Lulu's
countdown; in `<game>\fahrenheit\mods\ffxvr\art\odbar\`, or `-BarArtDir <folder>`); each goes in when it is complete, the zip is
made when at least one is (`-NoArt` skips it). It mirrors the mod zip's layout, `ffx-vr-<label>/mod/ffxvr/art/targets/` and
`.../art/odbar/`, so a player extracts both zips into the same folder and runs `tools\install-mod.ps1`, which copies each
art folder when it is there (and never deletes an installed `art\` when a later zip has none; only `-Uninstall -Purge`
does). `art/targets/` holds the eight PNGs (and `arrow.png` when the pack has it) and `ART-NOTICE.txt` ("Generated with Google
Gemini and upscaled with Upscayl by the project owner; AI-generated; no rights claimed, free to use. Optional: without it the
mod draws plain targets."); `art/odbar/` holds the seven PNGs `tools/target-art/bar_art.py` cuts (frame, track_fill,
track_empty, plate, zone, cursor_down, cursor_up) and its own `ART-NOTICE.txt` ("Generated with AI by the project owner (a
sprite sheet, cut with tools\target-art\bar_art.py); AI-generated; no rights claimed, free to use. Optional: without it the
mod draws its plain overdrive bar."). Without a pack the step prints a note and the release goes on. The art is the owner's own AI-generated art: it is never in the repository, and never in the mod's zip
(a guard fails the package on any `art\` folder there). Attach it to the GitHub release as a separate, optional download.
**Nexus and other hosts ask whether a file contains AI-generated content: tick that disclosure for the art zip.**

Not in the zip: settings of any kind (`ffxvr.ini`, or Fahrenheit's `state\` files: the mod writes its settings at the
first change), a player's own hand packs and FMV depth (in Fahrenheit's state folder since 0.2.0-alpha.2),
Fahrenheit or any of its DLLs (its distribution guide: never), logs, captures, bone
labels, `.bak`, the target art packs (a separate optional zip, above); Fahrenheit and FFX-60fps (separate projects, own licences and releases; the
README sends players to them). The README puts the HD texture pack last, as an optional
"later" step: most players won't start with it.

Fahrenheit for zip players: players download the official release zip
(`fahrenheit_release_windows_v1.1.0.zip`, the Windows one) from the Fahrenheit releases page and
extract it into `<game>\fahrenheit\` (README-zip section 2); nobody has to build Fahrenheit. The
README names the recommended (tested) release and commit from `tools/paths.ps1` (`{FAHRENHEIT_RELEASE}`,
`{FAHRENHEIT_COMMIT}`; its zip name is `fahrenheit_release_windows_{FAHRENHEIT_RELEASE}.zip`, which
`tests/pins.py` checks), and `install-mod.ps1` shows the version it finds. Bundling a Fahrenheit
build would still be allowed for the LGPL code but not for its assets folder (section 2).

The source release is the repo itself at the tag. The repo must stay free
of: game files of any kind (VBF contents, `.phyre`, shaders, textures,
models - including the PS2 Tidus model used for the skeleton work, which
lives outside the repo), texture packs, RenderDoc captures, eye-image
captures (`seq_*.bmp`, `img_*.bmp`), the texture pack archive, `_ext/`
clones. `.gitignore` covers these today; check `git ls-files` before
tagging. The docs quote addresses and short disassembly from `FFX.exe`,
which is normal for a modding project; keep it to what is needed (no
bulk dumps).

## 2. Licences, component by component

| Component | Licence | In the zip? | Obligation |
|---|---|---|---|
| Fahrenheit (framework we run in; `Fahrenheit.Core` etc.) | LGPL-3.0-or-later; its `assets` folder is NOT free (forks of Fahrenheit only) | **No** - users install Fahrenheit themselves | Our module links against it as a "work that uses the library": we may use any licence; must not bundle their assets; credit + link. Do not redistribute a Fahrenheit build (the assets clause makes a bundled copy questionable). |
| Fahrenheit SDK (`Fahrenheit.Sdk`, the build-time package, from nuget.org; version = `$FfxvrFhSdkVersion` in `tools/paths.ps1`, 1.0.0) | part of Fahrenheit | No | none beyond the above |
| OpenXR loader + headers (Khronos, NuGet `OpenXR.Loader` / `OpenXR.Headers`) | Apache-2.0 | **Yes** (`openxr_loader.dll`) | ship the Apache-2.0 text and the package's NOTICE in THIRD-PARTY-NOTICES; state that the DLL is unmodified |
| Dear ImGui / Hexa.NET.ImGui | MIT | No - we call Fahrenheit's copy | credit only |
| Direct3D 11, DXGI, D3DCompiler, XInput, PSAPI | Windows system libraries | No | none |
| FFX-60fps (peternguyenst) | Apache-2.0; its MinHook is BSD-2-Clause | **No** - `tools/build-fps60.ps1` clones and builds it on the user's machine | credit + link. If we ever bundle its binaries: its LICENSE, NOTICE and MinHook's licence go in the zip. Audit: no code of theirs has been copied into `src/` (checked 22 Oct; only addresses learned from reading it, which is fine). |
| Farplane (topher-au) | **none**: no LICENSE / COPYING / NOTICE file anywhere in the repo, no licence in its README; only `AssemblyInfo.cs`'s "Copyright © 2016" (checked 2 Nov 2026, last commit 943b2c7 of Apr 2018). So all rights reserved | No | reference only (memory offsets, data layouts, which we re-verified in the exe ourselves; facts, not code); no code, data or resources copied, and none may be; credit + link (README "Standing on", THIRD-PARTY-NOTICES) |
| Re-Remastered texture pack (HitokageWorshipper, Nexus 244) | Nexus mod, author's permissions | **No** | `tools/install-texture-pack.ps1` works on the user's own download; link to the Nexus page; do not mirror |
| Virtual Desktop / VDXR, SteamVR | proprietary runtimes | No | nothing to ship; name them in the requirements (SteamVR: experimental from 0.1.0-alpha.2) |
| Our own code | to decide (see 3) | Yes | LICENSE file at the root and in the zip |

## 3. Our licence

**Decided (22 Oct 2026): MIT.** `LICENSE` at the root (copyright "mrpapa" -
change to a real name if wanted), SPDX headers in all five source files,
`THIRD-PARTY-NOTICES` at the root (the OpenXR loader with the full
Apache-2.0 text, credits for the rest), README licence and disclaimer
sections. The notes below were written before the decision.

Still "to be decided" in the README. Constraints: nothing we ship is
copyleft-contaminated (Fahrenheit is used, not copied; OpenXR is Apache).
Candidates: **MIT** (simplest, what most mods use) or **Apache-2.0** (same
family as the OpenXR loader, adds a patent grant). Either is fine; pick
one, add `LICENSE`, put the SPDX id in `ffxvr.csproj`
(`<PackageLicenseExpression>`) and the `.vcxproj` has no field, so a
header comment in the two `.cpp`/`.h` files. Note in the README that the
mod contains no game assets and that the game must be bought.

## 4. The Fahrenheit dependency

**Fahrenheit 1.0 (.NET 11 x86 and x64, the Visual C++ Redistributable, Fahrenheit installed anywhere, its
launcher and mod manager):** the checklist of the move is [docs/fahrenheit-1.0.md](fahrenheit-1.0.md); what the tools
expect is in [docs/setup.md](setup.md), "Fahrenheit 1.0.0: what the tools expect".

Built against `Fahrenheit.Sdk` **1.0.0** (`$FfxvrFhSdkVersion` in `tools/paths.ps1`; `ffxvr.csproj`'s SDK version must
equal it, build-mod and package-release check), and tested on the official releases **v1.1.0** (commit c649d29, the
recommended one: `$FfxvrFhVersion`, `$FfxvrFhCommit`) and **v1.0.0** (commit 4892fc6); both are in `$FfxvrFhTested`.
0.2.x and 0.3.x need Fahrenheit 1.0.x or 1.1.x: upstream says its hotfix releases stay compatible, and a mod built
against 1.0.0 loads into 1.1.x (not the other way round), so the tools accept any 1.0.x or 1.1.x and name the
recommended one (0.3.0-alpha.1, 30 Dec 2026: `docs/fahrenheit-1.0.md`, "Fahrenheit 1.1.0"). There are no more releases for the alphas of Fahrenheit:
FFX VR 0.1.0-alpha.2 was the last for 1.0.0-alpha12. The SDK and the `fahrenheit` package come from nuget.org only
(`src/managed/nuget.config`, into `_ext/nuget`), and build-mod logs where each came from. Our
module's own switch for Fahrenheit's ImGui DPI font scaling (FH-1, design-notes "Fahrenheit port") does nothing on
1.0, which turns that scaling off itself; removing it is on the deferred list. Options, then and now:
1. Build against an official release and state its version: done (built against 1.0.0, 1.1.0 recommended).
2. Pin a main commit and have users build Fahrenheit (`tools/build-fahrenheit-full.ps1`): now only
   the route for trying unreleased Fahrenheit code.
3. Not an option: bundling our own Fahrenheit build (assets clause above).

A version that moves to a new Fahrenheit carries the update steps in its CHANGELOG entry ("**Updating from ...**"),
which becomes the release notes: delete `fahrenheit\bin`, extract the new Fahrenheit zip, run the new `Install.cmd`,
`Check setup.cmd`, `Play.cmd`; saves, settings and mods are kept.

Also record the exact FFX-60fps commit the mod was tested with, and the
game version (Steam build id). FFX-60fps (21 Dec 2026): 0.13 with `CFG-MENU=0` under `[rows]` in `fps60.ini`, tested by
the owner on 20 Dec 2026; the player docs tell players to use its latest release with that line (the cause of the
startup crash with CFG-MENU on: `docs/setup.md`, "Frame rate: the FFX-60fps mod"). From 0.3.0-alpha.1 also with
`PERF-002=0` there (its step-down misreads the headset's pacing in VR: the same section, "PERF-002=0").

## 5. Before the first tag

- [x] LICENSE (ours) + THIRD-PARTY-NOTICES (OpenXR Apache-2.0; credits for the rest) at the repo root
- [x] both copied into the release zip by the packaging script
- [x] `tools/package-release.ps1`: builds, assembles the zip from a clean folder (never from the live mod folder - it has the ini, logs and captures), writes a SHA-256 next to it
- [x] version: one place (`ffxvr.csproj` `<Version>`, now `0.3.0-alpha.1`) flowing into the assembly's informational version,
  the manifest, and (through `src/native/ffxvr_version.h`, written by build-mod) the native DLL's `ffxvr_build_info`; both
  shown in the F8 overlay's header (the version, the native one in its tooltip), in the Developer tab, and at the top of
  `ffxvr_diag.log`; package-release names the zip from it.
  The tag is `v` + it (release procedure below)
- [x] CHANGELOG.md
- [x] README: player-facing (requirements, install in brief, first-run notes, known issues, bug reports, credits,
  disclaimer). **Still to do: screenshots or a short clip** (placeholder comment at the top of README.md)
- [x] `ffxvr.ini` defaults reviewed (Nov 2026, release prep notes): no change to the play defaults; questions for the owner
  on battle_transition (code 2, the owner runs 1), dream_overlay (code 1, the owner runs 0) and hd_cluster_cache (code 0,
  the owner runs 1). **Decided 17 Nov 2026 for 0.1.0-alpha.1:** the owner's values: `battle_transition` 1,
  `hd_cluster_cache` 1 (`dream_overlay` is 1 on both sides now); also `vr_hands` 1, `od_gest_auron` 2 and his Bushido
  target placement (`od_targets_dist2` 0.76, `od_targets_size` 1.6, `od_targets_time` 2)
- [x] debug-only defaults: every diagnostic off for a fresh install (diag_load_lines 1 -> 0; the new diag_verbose gates
  the periodic lines, the legacy markers' 1 s "window:" line, the camera trace and Ctrl+F9's 100 MB dump);
  `ffxvr_diag.log` per session and capped at 4 MB (64 MB while any diagnostic is on; since 0.2.0-alpha.1 in Fahrenheit's
  `logs\<session>\` folder, so no `.prev.log`); `tools/set-logging.ps1 -Profile
  Release|Verbose|Dev` (players are pointed at Verbose: more logging, no hooks; Dev is the developer's set); hands_dev was
  already 0
- [x] `git ls-files` audit (2 Nov 2026): no personal paths, no game files, captures or binaries; three research notes
  had the research container's `/home/...` path (made relative). The handle `mrpapa` (LICENSE, csproj Authors) and
  `mrpapa987` (the repo URL) are intended
- [x] issue templates (`.github/ISSUE_TEMPLATE/bug_report.yml`, `feature_request.yml`, `config.yml`) and a release notes
  template (`.github/release-template.md`)
- [ ] GitHub (the owner, on the site): repo description, topics (ffx, final-fantasy-x, vr, openxr, fahrenheit, quest,
  virtual-desktop), Issues enabled (Discussions optional: `config.yml` links to it), make the repository public
- [ ] Nexus / Reddit posts link to the GitHub release, never to a rehost
- [ ] ImGui text is a printf format (Hexa passes `ImGui.Text*`'s string as the format): a stray `%` prints garbage or kills
  the game. Before every release this must print nothing (Git Bash or WSL, from the repo root); fix a hit with `%%`:
  ```
  grep -noE 'ImGui\.(Text|TextWrapped|TextDisabled|TextColored|BulletText|LabelText|SetTooltip|SetItemTooltip)\(("([^"\\]|\\.)*"|[^";])*' src/managed/*.cs | grep -E '[^%]%[^%]|%$'
  grep -nE '^\s*(\+|"|\$")' src/managed/*.cs | grep -vE 'ImGui\.' | grep -E '[^%]%[^%]|%$'
  ```
  The first checks each call up to its `;` (so a slider's `"%.1f"` later on the line is not a hit), the second the
  continuation lines of a call split over several lines (review any hit by hand: a log line is fine).
  **The rule:** every **non-literal** argument of `ImGui.Text*` / `SetTooltip` goes through `esc()` (diag7.cs): fields,
  helper return values (our own status helpers included: a string built elsewhere is invisible to the two greps above, as
  uidepth's "UI on NN% of the panel" was), native, file and game strings, exception messages, paths. The only exemption is
  an interpolated string whose holes are numbers or our own literal ternaries. Slider/drag formats (`"%.1f"`) are formats
  on purpose; widget labels are not formatted.
  A third, catch-all command lists every string literal with a lone `%` anywhere in the managed code:
  ```
  grep -nE '"[^"]*[^%]%[^%]|"%[^%.]' src/managed/*.cs | grep -vE '^\S+:\s*//' | grep -vE '"%\.[0-9]+f[^"]*"'
  ```
  Known hits, all fine (17 Nov 2026, release-alpha1; the first two commands print nothing): `diag7.cs` `esc()` itself;
  `hd_cache.cs` `closed (vram use ... % of ...)` (a log line); `module.cs` `(i % 9) % 4` in "reset calibration" (a
  modulo) and the `fmv_depth_flat_subs` line's comment (`15 %`); `uidepth.cs` `UI on ...% of the panel` (shown through
  `esc()`); `fmv_relief.cs` "The bottom 15% of the picture" (a tooltip: `ui_check` hands it to `vrp_tooltip`, which shows
  it through `esc()` or `TextUnformatted`); the `SliderInt` formats `"%d"` (`eye_jump.cs`, `quest_ctl.cs`), `"x%d"`
  (`sphere_fast.cs`) and `"%d ms (0 = off)"` (`cpu_report.cs`, hitch_ms; 0.3.0-alpha.1), formats on purpose; `sphere_log.cs` `k_sph_charset` (the game text's decode table, a constant
  that is indexed, never displayed). Any other line needs a look.

## 6. Open questions

- ~~Farplane's licence~~: it has none (section 2); kept in the credits as a reference only.
- Whether the Fahrenheit crew is fine with a mod depending on `main`; ask them.
- Code signing: not required; mention in the README that the DLLs are unsigned and SmartScreen may complain.

## 7. Release procedure

**For 0.1.0-alpha.1 (17 Nov 2026)** the delivery is a GitHub **pre-release** for one volunteer tester (Quest 3 +
Virtual Desktop), with the mod zip, the optional target art zip and their two `.sha256` files attached. The zip now also
carries `TESTING.md` and the controller diagrams. The repository is made public for it, with Issues as the place to
report. The fresh-install defaults that changed are listed in docs/setup.md, "Defaults and an existing ini".

**Status (3 Nov 2026): experimental.** The release tools (`package-release.ps1`, `set-logging.ps1`, `install-mod.ps1`'s
`-ResetLogging` / `-DeleteLogs` / `-Purge`, the fresh-install defaults) were reviewed and run in a sandbox, and the new
build runs on the developer's setup without breaking it, but the player-side tests (release-prep test steps 3-7: the
logging profiles, a fresh install from the zip, no headset, uninstall) have not been run on Windows yet. Before the first
public tag, have a second person run them on a separate install.

**For 0.1.0-alpha.2 (December 2026)** the same delivery (a pre-release), for the testers of GitHub #1-#3: the zip adds
`Install.cmd`, `Check setup.cmd` and `Play.cmd` at its root and `tools\check-setup.ps1`; the steps below are unchanged,
with `0.1.0-alpha.2` for the version.

**For 0.2.0-alpha.1 (December 2026)** the same delivery (a pre-release), now on Fahrenheit 1.0.0 and .NET 11, with a
second asset, `ffxvr.zip`, for Fahrenheit's mod manager. The work is on the branch `release-0.2`: `publish-release.ps1`
works only on a clean `master`, so `release-0.2` is merged into `master` first (by the owner). Run step 2 with
`FFXVR_RELEASE=1`. What has been tried in the headset so far, and what not: `docs/fahrenheit-1.0.md`, "Phase 3".

**For 0.3.0-alpha.1 (30 December 2026)** the same delivery (a pre-release). Fahrenheit 1.1.0 is the recommended release
and 1.0.x still works (the mod is still built against `Fahrenheit.Sdk` 1.0.0: section 4); FFX-60fps gets `PERF-002=0`
next to `CFG-MENU=0`. The work is on the branch `release-0.3`, merged into `master` by the owner before the script runs.
Its CHANGELOG entry is already dated (30 December 2026): the script keeps a dated entry, so change the date and commit
it first if the release goes out on another day.

**The script (from 0.1.0-alpha.2): `tools\publish-release.ps1`** (or double-click `tools\Publish-Release.cmd`) does steps
4-8 and step 1's CHANGELOG date, asking before anything that can't be taken back. It checks for a clean master that is up
to date with GitHub and an unused tag; dates the CHANGELOG entry and commits it ("Release <version>"); removes this
version's old outputs from `dist\`, packs with `package-release.ps1 -Version <csproj version>` and checks the zip's contents
and SHA-256; asks whether the smoke test (step 5) passed; writes `dist\release-notes-<version>.md` from
`.github/release-template.md` (the CHANGELOG entry without its Requires paragraph, its known issues, the art packs found in
the art zip, the SHA-256 values); and, after one more question, tags the packed commit, pushes master and the tag together
(`--atomic`: both or neither) and publishes the release (a pre-release for an -alpha / -beta version) with the zips. With the
GitHub CLI signed in (`winget install GitHub.cli`, `gh auth login`) it publishes from the console; without it, or if
`gh release create` fails, it opens GitHub's new-release page for the tag, puts the notes on the clipboard and opens Explorer
at the zip. `-DryRun` does everything up to the notes and stops. A stopped run can be run again: a dated CHANGELOG is kept,
and a tag it made on the same commit (pushed or not) is reused, so a run that stopped after the push only makes the GitHub
release. You still do steps 1 (the version and the CHANGELOG entry), 2 (the checks) and 3 (build and try it) yourself.

1. **Version.** Set `<Version>` in `src/managed/ffxvr.csproj` (e.g. `0.2.0-alpha.1`); move the CHANGELOG entry from
   "unreleased" to the date, and set README's status line ("**Status: alpha (<version>, ...)**"). Commit. The native
   version string, the manifest and the zip's name come from the csproj; the pins check the CHANGELOG and README's status
   line against it (the examples in the bug template and the tester checklist are worth updating too).
2. **Checks.** The pins with the release switch exit 0: `FFXVR_RELEASE=1 python3 tests/pins.py` (Git Bash or WSL; in
   PowerShell `$env:FFXVR_RELEASE = '1'; python tests/pins.py`). It needs only Python 3: the versions, the Fahrenheit
   zip name, the prerequisites and the docs agree, and every tools `.ps1` passes its static checks; with
   `FFXVR_RELEASE=1` a placeholder still in a doc (one token in capitals ending in `_TBD`, such as the one once used
   for the FFX-60fps version) is a FAIL instead of a SKIP. Also `bash tests/odsword/run.sh` (g++). Section 5's printf
   greps print nothing but the known hits; `git status` is clean; `git ls-files` has nothing
   new that should not be public (no art, no game data, no personal paths); the docs' relative links and image paths
   resolve; every F8 label the docs quote is in the code.
3. **Build and try it** on the game PC (`tools\build-mod.ps1`).
4. **Package**, from the clean, committed checkout (no tag is needed yet: the zip is named by `-Version`):
   `powershell -ExecutionPolicy Bypass -File .\tools\package-release.ps1 -Version 0.2.0-alpha.1`
   (it warns if `-Version` is not the csproj's, or if the tree is dirty). Out: `dist\ffx-vr-0.2.0-alpha.1.zip` and its
   `.sha256`, `dist\ffxvr.zip` (for Fahrenheit's mod manager) and its `.sha256`, and, when a target art pack is in the game's mod folder (`art\targets\`, or `-ArtDir`; the bar art
   `art\odbar\`, or `-BarArtDir`), `dist\ffxvr-target-art-0.2.0-alpha.1.zip` and its `.sha256` (its listing shows which
   packs went in). Read the listing it prints: `Install.cmd`, `Check setup.cmd`, `Play.cmd`, `README.md`, `TESTING.md`,
   `LICENSE`, `THIRD-PARTY-NOTICES`, `docs\img\` (two PNGs), `mod\ffxvr\` (eight files, `ffxvr.pdb` and `ffxvr_native.pdb` among them, and the two hand packs),
   `tools\` (with `check-setup.ps1`); no `art\` in the mod zip.
5. **Smoke test the zip** on the game PC (the fail-safe tests in the release-prep notes; from 0.1.0-alpha.2 by
   double-clicking `Install.cmd`, `Check setup.cmd` and `Play.cmd` in the extracted folder): a fresh install into a game folder
   with no settings (no `ffxvr.ini`, no `fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule`) (the FFX VR window is open at the start; its header shows the version and no amber "log: N on", and there is no Developer tab; `ffxvr_diag.log` stays small;
   in first person the generic glove hands show: VR hands are on by default), a start without the
   headset, `install-mod.ps1 -Uninstall -Purge`. Move your own `fahrenheit\mods\ffxvr` folder and your
   `fahrenheit\state\global\ffxvr\` folder (settings, own hand packs, 3D movie data) aside first and put them back afterwards
   (`-Purge` deletes the mod folder's logs, captures and the art folder; never the state folder, `fmvdepth\` or a folder of
   yours under `hands\`). Also test the move:
   an `ffxvr.ini` from an older build in the mod folder and no settings file; after one start the ini is
   `ffxvr.ini.migrated` and F8 shows its values. The zip's `tools\` has no
   `paths.local.ps1`: if the game is found through that file, set `FFXVR_GAME_DIR` for the test.
   If anything needs a fix: fix, commit, package again. Nothing has been published yet.
6. **Tag and push**, only after the smoke test passed, on the commit that was packaged:
   `git tag -a v0.2.0-alpha.1 -m "FFX VR 0.2.0-alpha.1"`, `git push origin master`, `git push origin v0.2.0-alpha.1`.
7. **GitHub**: make the repository public and check that Issues are enabled (section 5's GitHub item; the whole history
   and every commit's author e-mail become public with it).
8. **GitHub release** from the tag: title `FFX VR 0.2.0-alpha.1`, tick "Set as a pre-release", body from
   `.github/release-template.md` + the CHANGELOG entry + the SHA-256 values; attach the mod zip, its `.sha256`, `ffxvr.zip`
   and its `.sha256`, the art zip and its `.sha256`. The art zip is AI-generated art: the release notes say so (the template has the sentence).
9. **Your own setup afterwards.** The release defaults are for players; for development keep (or restore) the diagnostics
   with `tools\set-logging.ps1 -Profile Dev` (and `-Profile Release` to see what a player gets). A new build keeps existing
   settings' values: a text older than `ini_rev` 2 reads diag_verbose as 1 and is saved as the current rev with it a few seconds
   after the start (one older than rev 1 still gets the loads build's load_lock_release / heat_haze migration, one older than
   rev 3 gets `vr_hands_views` + 16, the hands on the 3D cinema screen).
   Your own settings keep every value as you had them (moved from `ffxvr.ini` into Fahrenheit's global state file at the
   first start of 0.2.0-alpha.1); only a fresh install gets the new defaults.
10. Nexus / Reddit posts link to the GitHub release, never to a rehost.
