# Working setup

**Since 18 December 2026: Fahrenheit 1.0.0 and .NET 11; since FFX VR 0.3.0-alpha.1 (30 December 2026) Fahrenheit 1.1.0
recommended.** FFX VR 0.2.0 and later need Fahrenheit 1.0.x or 1.1.x. The first configuration (16 October 2026, on a
source build of Fahrenheit) is in "History" at the end of this section.

## Fahrenheit 1.0.0: what the tools expect

- **The release.** `fahrenheit_release_windows_v1.1.0.zip` from Fahrenheit's releases page (tag `v1.1.0`, commit
  c649d29; the page also has a Linux zip, which is not for us, so the docs always name the Windows one). It holds `bin\`, `fhstart.exe` (its launcher) and `legal\`. It holds no `mods\loadorder`: our
  installer makes that file. `tools/paths.ps1` names the recommended release (`$FfxvrFhVersion`, `$FfxvrFhCommit`,
  `$FfxvrFhZip`) and every tested one (`$FfxvrFhTested`: v1.0.0, 4892fc6, and v1.1.0). `tools/install-fahrenheit.ps1
  -Zip <zip>` installs it (INSTALL-ALPHA step 4).
- **Built against 1.0.0, run on 1.0.x and 1.1.x.** The mod builds against `Fahrenheit.Sdk` and `Fahrenheit` 1.0.0 from
  nuget.org (`src/managed/nuget.config`; `$FfxvrFhSdkVersion`, which the csproj must equal). The runtime binds a mod's
  reference to the `fh` assembly already loaded when that one's version is the same or higher, so the 1.0.0 build loads
  into 1.1.0; a build against 1.1.0 would not load into 1.0.x. Nothing FFX VR calls changed in 1.1.0, and both build
  for `net11.0`. The owner has played on 1.1.0 since 23 December 2026 with no Fahrenheit problem.
- **What 1.1.0 changes for us** (its tag's commits, read as facts; `docs/fahrenheit-1.0.md`, "Fahrenheit 1.1.0"):
  stage 0 starts the game with `_NO_DEBUG_HEAP=1` (no Windows debug heap: faster heap calls in the whole process);
  Fahrenheit's path normalisation hooks on `ClusterManager::loadPCluster`, `getPClusterByName` and `fiosUnifyFilename`
  are gone (#444), so the HD cluster cache (`hd_cache.cs`) now sees the game's raw paths: its `HDC:` lines on the
  owner's PC on 1.1.0 classify them correctly; F7 now pauses the game while it is open (#467: the main loop is skipped,
  and FMV, voice and SFX are paused); its mod manager writes `mods\loadorder` whole (#462: no stray tail lines), asks for
  the Visual C++ Redistributable 37025 (ours stays 37029, below) and keeps its own `imgui.ini` in `state\global\`;
  crash files are named `yyyyMMdd_HHmmss` (#468: our tools sort them by time, not by name).
- **Where it goes.** `<game>\fahrenheit\`, as before: the only place we test and describe. Fahrenheit 1.0 can run from
  any folder, so the tools accept one override: the environment variable `FFXVR_FH_DIR`, or
  `$FfxvrFhOverride = '<folder>'` in `tools\paths.local.ps1` (not in git). `Get-FfxvrFh` in `tools/paths.ps1` is the one
  function every script uses. An override without `bin\fhstage0.exe` in it is an error; there is no silent fall back.
- **How it is started.** `run-ffx.ps1` runs `fhstage0.exe "<full path to FFX.exe>"` (a relative path only worked from
  `<game>\fahrenheit\bin`).
- **What it needs installed.** The .NET 11 runtime and the Visual C++ Redistributable (14.52.37029 or later), each in x86
  and x64 (the same for 1.0.0 and 1.1.0: their `guide-install.md`; 1.1.0's mod manager accepts 37025 and up, 1.0.0's
  37029, so ours stays 37029 for both). Only the x86 ones are loaded into the game. The x64 ones are needed only by `fhstart.exe` and
  `fhmodmgr.exe`. So a missing x86 one stops `Install.cmd` and is a FAIL in `Check setup.cmd`; a missing x64 one is a
  warning. The detection reads what Fahrenheit's own mod manager reads (its `src/modmgr/src/ui/checks.cs`):
  - .NET: `InstallLocation` under `HKLM\SOFTWARE\dotnet\Setup\InstalledVersions\x86` (or `\x64`), in the registry's
    32-bit view. We then look for `shared\Microsoft.NETCore.App\11.*` there, in Program Files and in `DOTNET_ROOT`.
  - Visual C++: `Installed`, `Major`, `Minor`, `Bld` under `HKLM\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\X86`
    (32-bit view) and `\X64` (64-bit view). We compare major.minor.build as one version against 14.52.37029. The
    manager compares the three numbers one by one, so for a later 14.60 with a small build number it would say "too
    old" where we say "ok". We did not copy that.
- **The version policy** (`Get-FfxvrFhVerdict`): 1.0.x and 1.1.x pass (v1.0.0 4892fc6 and v1.1.0 c649d29 are
  "tested"); any `1.0.0-alpha*` fails with the update steps; 1.2 and later, and any other pre-release, is a warning
  (untested). On a 1.0.x, `Install.cmd` and `Check setup.cmd` add a note (INFO) that 1.1.0 is recommended, with the
  update steps below: optional.
- **Updating from 1.0.x to 1.1.0 (optional) or from 1.0.0-alpha12** (FFX VR 0.1.0-alpha.2 and older: needed): delete
  `<game>\fahrenheit\bin`, extract `fahrenheit_release_windows_v1.1.0.zip` into `<game>\fahrenheit\`, run the new
  `Install.cmd`, then `Check setup.cmd`, then `Play.cmd`. Saves, settings and mods are kept (they are in the folders next
  to `bin`). `Install.cmd` deletes nothing of Fahrenheit's.
- **Fahrenheit's mod manager** (`bin\fhmodmgr.exe`, opened by `fhstart.exe`). It lists the mods in `mods\` and takes
  those named in `mods\loadorder` as enabled. When Play is pressed in it, it writes `loadorder` again from the list it
  read when it started; its *Mods > Refresh Installed Mods* reads `mods\` and `loadorder` again. So `Install.cmd` (and
  `build-mod.ps1`, `install-texture-pack.ps1`) refuse to run while it is open, and say to use Refresh before Play in a
  manager opened (or left open) after an install. It can install FFX VR itself (*Mods > Install Mod*, pick
  `ffxvr.manifest.json`): that copies the mod folder, without our checks. Not the tested path.
- **Starting the game.** `Play.cmd` (`tools\run-ffx.ps1`) starts it exactly as the manager's Play does: `fhstage0.exe`
  from `<fahrenheit>\bin`, with the game's full path as its one argument (Fahrenheit's `guide-install.md`, "To launch
  manually"; the manager's `src/modmgr/src/ui/menu.cs`), and adds the transcript, the exit code and the log
  collection. The launcher or the manager can start it instead, and FFX VR loads the same way, but then the logs are not
  collected and zipped for you.
- **Keys.** F7 opens Fahrenheit's settings screen (FFX-60fps uses F7 for its own menu too); on 1.1.0 the game pauses
  while it is open (#467). F8 is FFX VR's.
- **Crash logs.** Stage 0 writes `<fahrenheit>\crash\<time>.log` and `.dmp`: for a crash, and also for any access
  violation or C++ exception that was then handled (the game can look frozen for 20 to 60 seconds while symbols are
  fetched). So a crash log can appear without a crash. A fail-fast exit (0xC0000409) is not captured. FFX VR installs no
  exception handler of its own for players (the developer-only `diag_crash_lastwords` below). The files name
  Windows user folders: a `.log` is looked at before it is posted publicly, a `.dmp` is sent only privately.
  `run-ffx.ps1` copies that run's `crash\*.log` into the run's gamelogs folder and never a `.dmp`.
  `check-setup.ps1` names the newest one.
- **Logs.** Fahrenheit 1.0 writes `<fahrenheit>\logs\<session>\core.log` and one log a module (ours:
  `FFXVR.FFXVRModule.log`). The session folder is named after the time the framework started, in UTC
  (`yyyyMMdd_HHmmss`); Fahrenheit's mod manager and launcher make such folders too, without our module log. Since
  0.2.0-alpha.1 FFX VR writes its own logs there as well (`ffxvr_diag.log`, `ffxvr_native.log`, `ffxvr_trace.log`,
  `ffxvr_stacks.log`, `ffxvr_frame.log`, `ffxvr_frame_auto.log`, `ffxvr_cbdump_NN.txt`): the module finds the folder at
  init (`src/managed/log_dir.cs`: the newest session folder that holds our module log and is named between the game
  process's start and now, so neither an older session's folder nor one named while the PC's clock was ahead) and hands it to the native DLL (`ffxvr_log_dir`, ABI 80) before the DLL writes its first line. Not found: the
  mod folder, as before, and `ffxvr_diag.log`'s first line says so. There is no `.prev.log` any more. Since 0.2.0-alpha.2
  the developer captures (`img_*.bmp`, `od_*_img_*.bmp`, `seq_*.bmp`, `*.dds`, `ffxvr_bones_*.bin`) go there too: they are
  diagnostics (the mod folder only when the session folder is not known). The pictures and texture dumps show the game:
  `run-ffx.ps1` says when the session folder holds any, so they are taken out before a zip is posted publicly. `run-ffx.ps1` names that run's session folder and zips it (`logs\run-*-fahrenheit-logs-<session>.zip`: the
  bug report Fahrenheit's docs ask for); `tools/paths.ps1` `Get-FfxvrLogSession` finds it.
- **The player's own data (0.2.0-alpha.2).** Fahrenheit's rule (`docs/design/state.md`) is that a mod keeps its data in its
  state, not in files of its own elsewhere; the mod folder is the mod's install (the mod manager copies a zip over it,
  `install-mod.ps1 -Uninstall -Purge` deletes it). So the player's own hand packs, the FMV depth and a developer's
  `bone_labels.txt` live in `<fahrenheit>\state\global\ffxvr\` (`hands\<pack>\`, `fmvdepth\`), the folder Fahrenheit 1.0.0
  makes for the mod and opens the global state file in (its `src/core/paths.cs` `get_for_module`); nothing of Fahrenheit's,
  its mod manager's or its launcher's deletes, lists or hashes anything under `state\`. The module takes the folder from
  the global state file's name (`src/managed/player_data.cs`, only when it is `...\state\global\ffxvr`) and hands it to the
  native DLL (`ffxvr_data_dir`, ABI 81). Reading: the state folder first, then the mod folder (an older install); hand
  packs of both folders are listed, and a name in both places is the player's own copy (one log line). At every start
  the module renames the player's own pack folders (under the mod folder's `hands\`, with a `hand.json` or a `.glb`, not
  the two shipped ones) and `fmvdepth\` into the state folder: one `Directory.Move` each, never over a folder already
  there, nothing copied or deleted; one it cannot move stays and is read where it is (a line each start). What moved: one
  line in the module log and `ffxvr_diag.log`. `tools/paths.ps1` `Get-FfxvrPlayerDir` gives the folders to the tools
  (`import-hands.ps1`, `convert-fmv-depth.ps1`, which do the same move first with the game closed:
  `Move-FfxvrPlayerData`); `check-setup.ps1` and `install-mod.ps1` say where the data is (`Get-FfxvrPlayerData`); no tool
  deletes it. The optional art pack (`art\`) stays in the mod folder: it is distributed content from a separate download
  (`Install.cmd` copies it), not something the player makes. **Backup: copy `<game>\fahrenheit\state\global\ffxvr\`** (the
  settings, the own hand packs and the FMV depth; `state\global\ffxvr\` under a Fahrenheit kept elsewhere).
  `check-setup.ps1` reads the newest session in which FFX VR ran for a hook that could not be installed:
  Fahrenheit's `MH_CreateHook() failed`, `MH_EnableHook() failed`, `MH_RemoveHook() failed` and `Late insertion
  rejected` lines, and our own `NOT queued` and `hook guard:` lines. Each is a FAIL that says it is from the last run's
  log, with its time. At the end of `Install.cmd` the same lines are WARN: only a new run can clear them, so they do not
  count against the install.
  The last run's crash in FFX-60fps (from `logs\run-*.txt`) is worded and counted the same way.
- **The load order.** `mods\loadorder` is read and written as Fahrenheit reads it: UTF-8 without BOM, a line a mod id,
  untrimmed. One function has the rule, `Get-FfxvrLoadOrder` in `tools/paths.ps1`, and `install-mod.ps1`,
  `build-mod.ps1`, `install-texture-pack.ps1` and `check-setup.ps1` all use it: a line that is our id once trimmed is
  ours and is written back as exactly the id, once; blank lines go (Fahrenheit 1.0 does not start with one); every
  other line stays as it is. `check-setup.ps1` says PASS only for an exact `ffxvr` line in a file without a blank line.
- **Other tools** (Fahrenheit's `docs/guides/guide-compat.md`, in our words). RivaTuner (RTSS) and Special K hook the
  same Direct3D calls. **RivaTuner** must have *Setup > General > Compatibility properties >
  "Use Microsoft Detours API hooking"* on: without it Fahrenheit's user interface (F7, its save and load screen) does not show, and neither does
  F8. **Special K**: its crash handler (`UseCrashHandler`) must be off for the game; Fahrenheit may still write crash logs
  and dumps for exceptions that are not crashes while it runs (unavoidable, says upstream). Fahrenheit supports mainline
  Special K, not UnX (Untitled Project X, no longer maintained). `check-setup.ps1` always prints an INFO line about
  them: RTSS when it is running (with the Detours setting); Special K when it is running or its `SpecialK32.dll` is in
  the game folder (with the crash-handler setting; a Special K DLL there under another name, such as `dxgi.dll`, is not
  detected, and the line says so); and "not found running" otherwise. Still a problem: close it and try again.
- **Never as administrator** (guide-compat: it does not work and is not supported). `check-setup.ps1` WARNs when its own
  window is elevated, and FAILs when Windows is set to run `FFX.exe` or `bin\fhstage0.exe` as administrator (the
  file's *Properties > Compatibility*, kept as `RUNASADMIN` under `AppCompatFlags\Layers` in HKCU or HKLM), with the fix:
  untick "Run this program as an administrator".

### History: the October 2026 game patch and the Fahrenheit alphas

The configuration first verified working on 16 October 2026: game launches through
Fahrenheit, F7 overlay opens, 15 modules initialized, zero hook failures.

Square Enix patched FFX on Steam on **1 October 2026**. Fahrenheit hardcodes
addresses into the game executable, and calls the post-patch executables the
**"P4" binaries**. Support for them landed on `main` between 2 and 4 October.

Release **alpha11 (19 September) predates the patch and does not work.** It fails
with `MH_ERROR_UNSUPPORTED_FUNCTION` on `signal_enter_save`, then crashes with
`System.ArgumentOutOfRangeException` on the first rendered frame.

Mixing alpha11's native loaders with freshly built managed code **also fails** —
worse, in fact, dying during module load with no error log. Commits #306 and #342
changed the native loaders, so both halves must come from the same commit.

From 30 October to 18 December 2026 the mod ran on the official release v1.0.0-alpha12 (tag 7e85839,
20 October), the first release with P4 support, and on .NET 10. FFX VR 0.1.0-alpha.2 is the last release for it.
Until 30 October the mod was built against a source build of commit ecb6702, which carries the same
version string. Why not main then: `docs/design-notes.md`, the Fahrenheit port section.

## Required

| Component | Version used | Notes |
| --- | --- | --- |
| Visual Studio **Build Tools 2026** | 18.11.12306.390 | winget id is `Microsoft.VisualStudio.BuildTools` — no year in the id |
| → Desktop development with C++ | | required for stage0/stage1 |
| → .NET desktop build tools | | required for a full build |
| → vcpkg component | | only for building Fahrenheit from source; then run `vcpkg integrate install` once |
| .NET SDK | 11.0.x | 64-bit SDK is fine; `build-mod.ps1` stops without an 11.x one |
| .NET runtime, **x86** | 11.0.x | separate install; the mod is a 32-bit managed plugin |
| .NET runtime, x64 | 11.0.x | only for Fahrenheit's launcher and mod manager |
| Visual C++ Redistributable, **x86** (and x64) | 14.52.37029 or later | Fahrenheit 1.0's stage 0 and stage 1 need it; x64 only for its launcher and mod manager |
| Git | 2.43 | |
| PowerShell 7 | 7.6.7 | |
| Virtual Desktop Streamer | | **the** runtime: its VDXR provides the active 32-bit OpenXR runtime (the only one in use since SteamVR problems). SteamVR: experimental (Steam Frame and Valve Index controller bindings from 0.1.0-alpha.2, `src/native/ffxvr_xrbind.h`; the Steam Frame confirmed working by a tester, the Valve Index untested, testers welcome) |

VS Build Tools 2019 and 2022 may remain installed; the build script picks the
highest version with the C++ workload.

## Known build quirks (Fahrenheit source build only)

**`dbghelp.dll` is not copied by the build.** `Fahrenheit.Stage0.vcxproj` tries to
copy `dbghelp.dll`, `symsrv.dll` and (since #369) `dbgcore.dll` from
`Windows Kits\10\Debuggers\x86\`, which only exists if Debugging Tools for Windows
is installed. The build reports `MSB3030` errors and exits 1, but `fhstage0.exe`
itself links fine; `build-fahrenheit-full.ps1` recognises exactly these errors.

`dbghelp.dll` is a **load-time import** of `fhstage0.exe` (commit #306 turned
stage0 into a stub debugger; `MiniDumpWriteDump` lives there), so stage0 will not
start without it. `symsrv.dll` is not imported and can be ignored.

Workaround used:

    copy C:\Windows\SysWOW64\dbghelp.dll <artifacts>\deploy\rel\bin\

The proper fix is installing Debugging Tools for Windows via the Windows SDK.

**Exit code 1 does not mean failure here.** Check whether the four native
artifacts exist and are dated today instead:
`fhstage0.exe`, `fhstage1.dll`, `minhook.x32.dll`, `nethost.dll`.

## Game install

Tested in the default Steam location, `C:\Program Files (x86)\Steam\steamapps\common\FINAL FANTASY FFX&FFX-2 HD Remaster`.
The scripts find the game through Steam on any machine; `tools/paths.ps1` explains
the overrides (`FFXVR_GAME_DIR`, `tools/paths.local.ps1`).

Living under Program Files turned out **not** to be a problem: Fahrenheit writes
its logs, config and state there without elevation. Do not run the game or
Fahrenheit as administrator — Fahrenheit's docs say that breaks startup.

FFX.exe as tested: 10,687,744 bytes, PE timestamp 2026-09-10,
sha256 `0537b2a1047f3266e73495cd4e35f63f0777f4231d417699f979954686da686d`.
If a future Steam patch changes this, expect everything to break until upstream
re-maps the addresses again.

## Scripts

| Script | Purpose |
| --- | --- |
| `tools/check-prereqs.ps1` | Reports toolchain, OpenXR runtime registration, Steam paths |
| `tools/check-setup.ps1` | The player's setup check (in the release zip; `Check setup.cmd`): read-only, a PASS / WARN / FAIL list with a fix per problem, saved to `logs\setup-check-*.txt`; install-mod.ps1 runs it at the end |
| `tools/build-fahrenheit-full.ps1` | Optional source build: clones if needed, checks out the tested release (`-Commit` for another, `-Latest` for main), full msbuild build, reports native artifacts |
| `tools/install-fahrenheit.ps1` | A developer's tool. `-Zip <zip>`: installs the official release zip; without it, copies the source build. Into `<game>\fahrenheit\bin` (cleared first; config/mods/saves untouched; from a zip also `fhstart.exe` and `legal\`), adds dbghelp.dll if missing, prints the version, commit and signature it installed |
| `packaging/install-mod.ps1` | The player's installer (in the release zip as `tools\install-mod.ps1`; `Install.cmd`). It checks Fahrenheit (found, 1.0.x or 1.1.x) and the four prerequisites (.NET 11 x86 and x64, Visual C++ x86 and x64). Everything missing is offered in one callout (what; from Microsoft through winget; each exact command, e.g. `winget install --id Microsoft.DotNet.Runtime.11 --architecture x86 -e --source winget --accept-package-agreements --accept-source-agreements`; size; the UAC prompt), then "Install them now? [y/N]" (default No) in an interactive console only; `-InstallPrereqs` is the yes (it installs without asking); without it, with the input redirected, with `-NonInteractive` (the script's own switch or PowerShell's), or without winget, it installs nothing and prints the commands and the download pages. winget runs in a `try` (one that cannot start does not end the script), its output is read as UTF-8 and shown, then its exit code (decimal and hex). After winget it looks again, and each part that is still missing gets one line with its own download page. A part whose state could not be checked is not offered. A missing x86 part or a missing Fahrenheit stops the install (`-Force` overrides: for one installed where the checks do not look). An alpha Fahrenheit always stops it, `-Force` or not: the mod cannot load into one. A missing x64 part is a warning. It refuses while `FFX.exe`, `fhstage0.exe` or `fhmodmgr.exe` runs. It deletes nothing of Fahrenheit's. `check-setup.ps1` stays read-only (its FAIL line says Install.cmd can install it) |
| `tools/selftest-paths.ps1` | A developer's one-time check on Windows PowerShell 5.1: read-only, it runs `paths.ps1`'s pure functions (the Fahrenheit version policy, the Visual C++ comparison, the load order's lines, the "full path" test of an override) over the case tables that `tests/pins.py` also holds, prints PASS / FAIL a case and a summary, then shows what the detection finds on the PC |
| `tools/package-release.ps1` | Builds (`build-mod.ps1 -NoDeploy`) and packs the player zip into `dist\` with its README and installer; see `docs/release.md` §1 |
| `tools/paths.ps1` | Shared by all scripts: repository root, game folder (env var / local file / Steam), Fahrenheit's folder (env var / local file / `<game>\fahrenheit`), the .NET and Visual C++ detection, the Fahrenheit version policy |
| `tools/run-ffx.ps1` | Launches via Fahrenheit (the game's full path as the argument), captures console and game-side logs, and that run's Fahrenheit crash logs (`.log` only) |
| `tools/convert-fmv-depth.ps1` | (Experimental) Makes FMV depth (`fmvdepth\*.fvd`) from your own game copy on your GPU; see "FMV depth" below |

The old managed-only `tools/build-fahrenheit.ps1` was deleted on 30 October 2026:
it reset `_ext\fahrenheit` to main and rebuilt it, which silently replaced the
source build that the rollback (`install-fahrenheit.ps1` without `-Zip`) installs.

## Deploying a build

`install-fahrenheit.ps1` does this. By hand: copy everything from the release
zip's `bin\` (or `_ext\fahrenheit\artifacts\deploy\rel\bin\`) over
`<game>\fahrenheit\bin\`. Clear the destination first so removed files do not
linger — `fhatelier.*` and `fheedit.*` were deleted upstream on 13 October and
will be stale against a current `fh.dll`.

Do not touch the sibling `config`, `mods`, `saves`, `state` and `logs` folders.
`mods\loadorder` lists mod ids to load, one per line; empty means load none.

## Frame rate: the FFX-60fps mod

The game's logic is a fixed 30 Hz step and cannot be uncapped. The VR setup
uses [peternguyenst/FFX-60fps](https://github.com/peternguyenst/FFX-60fps)
(Apache-2.0) alongside Fahrenheit: it keeps the logic at 30 Hz and draws N
frames per logic tick (`fps=60/90/120...`), interpolating the camera and the
characters, so our hooks see a camera upload - and a head pose - per drawn
frame. Players install its latest release per its own README, with `CFG-MENU=0`
and `PERF-002=0` under `[rows]` in `fps60.ini` (below); for developers,
`tools\build-fps60.ps1` clones its newest code, builds it (VS toolset v145, or
the newest installed), installs it and writes `CFG-MENU=0` and `PERF-002=0`:

    powershell -ExecutionPolicy Bypass -File .\tools\build-fps60.ps1 -Fps 60
    powershell -ExecutionPolicy Bypass -File .\tools\build-fps60.ps1 -Uninstall

Files it puts next to FFX.exe: `dbghelp.dll` (proxy loader; the game imports
dbghelp.dll, so it loads at start), `fps60_ffx.dll`, `fps60.ini`. Fahrenheit
launches the game through fhstage0.exe and does not use a dbghelp proxy, so the
two coexist. `fps60.log` (game folder, collected by run-ffx.ps1) says what the
mod found and enabled.

**CFG-MENU=0: the startup crash and its cause** (GitHub #1 and #3; cause found 21 Dec 2026). Two testers with
FFX-60fps 0.13 at `fps=90` had the same startup crash: a white window, then back to PowerShell, right after FFX-60fps
logged "fps60 ready", with "Process exited with code 0xC0000005" and `fps60_ffx!` frames in Fahrenheit's stack. A tester
(issue #3) then found that FFX-60fps pre-release 0.4 worked, which narrowed it down. What the crash dump, the logs and
FFX-60fps's source show:

- FFX-60fps's CFG-MENU row (its own rows in the game's Config page) is on by default in every version, and the shipped
  `fps60.ini` has no CFG-MENU line. The row is installed on FFX-60fps's own startup thread, and from 0.5 on that install
  reads the game's text language through the game's own getter (0.4 reads it only when the Config page is drawn, which
  is why 0.4 works).
- Under Fahrenheit that happens before the game's entry point has run: Fahrenheit's stage 1 holds the entry point while
  it starts .NET and every mod's `init`. FFX VR's `init` runs there too, which makes that window longer; nothing of
  FFX VR is in the crash path (its native DLL was not even loaded yet).
- The getter writes a line through the game's log function. Its logger is created at that first call and registers
  itself with `atexit`, which faults because the game's C runtime has not started yet. FFX-60fps catches the fault, but
  the game's logger is left half-built, so the game's next log line, on its own main thread, faults with no handler,
  and the game exits with 0xC0000005. Without Fahrenheit the entry point runs at once, long before FFX-60fps gets
  there, which is why FFX-60fps alone does not show it (inferred: not tried here).
- `CFG-MENU=0` under `[rows]` keeps the row from installing. Confirmed on the developer's PC on 20 Dec 2026: FFX-60fps
  0.13 with `CFG-MENU=0`, Fahrenheit 1.0.0 and FFX VR 0.2.0-alpha.1 at `fps=90` started and played with no problems
  (`fps60.log`: "row CFG-MENU OFF (ini)", "fps60 ready"). What it costs: FFX-60fps's rows in the game's Config page
  (its settings stay in `fps60.ini`). `_NO_DEBUG_HEAP=1` is not expected to help: the debug heap only adds the first,
  handled fault.

The tools read the line as FFX-60fps does (`tools\paths.ps1`, `Get-FfxvrFps60CfgMenu`): `tools\check-setup.ps1` gives a
PASS when it is off and a WARN when it is on or not set, and its advice for a crash in `fps60_ffx!` names `CFG-MENU=0`
first; `Install.cmd` explains it and asks before it sets the line (`-SetFps60CfgMenuOff` is the yes; a copy
`fps60.ini.ffxvr-bak` first); `game-settings.ps1 -Fps` and `build-fps60.ps1` set it. The full write-up (the dump's
analysis, the bisect by tag, the test plan) is kept outside the repository, because the dumps it reads hold Windows user
paths.

**PERF-002=0: FFX-60fps's step-down, wrong in VR** (0.3.0-alpha.1). FFX-60fps's PERF-002 row is on in every version
(0.1 to 0.13: the row's default is 1, and its shipped `fps60.ini` has `PERF-002=1` under `[rows]`). It measures the
frame time at the game's main loop in windows of 120 frames, and when two windows in a row are under 55/60 of the rate in
force it steps the rate down to the highest 30 fps notch the measured rate holds (90 to 60, ... to the stock 30), then
retries after 20 s, doubling to 640 s; a retry that fails at the same measured rate counts as "a frame cap outside the
game" and stops the retries until the rate is changed. In VR the game's frames are paced by the headset's frame waits
(xrWaitFrame at Present), which it reads as a PC that cannot hold the rate: on the owner's PC it stepped 90 to 60, blamed
a frame cap and held 60 fps through battles. `PERF-002=0` keeps the `fps=` rate; a PC that really cannot hold it is
better served by a lower `fps=` (and FFX VR's own slow-GPU guard). The tools handle it as CFG-MENU: `tools\paths.ps1`
reads and sets it as FFX-60fps reads it (`Get-FfxvrFps60Perf002`, `Set-FfxvrFps60Perf002Off`, both on the shared
`Get-FfxvrFps60Row` / `Set-FfxvrFps60RowOff`); `check-setup.ps1` gives a PASS when it is off and a WARN otherwise;
`Install.cmd` asks one question for both rows ("Set CFG-MENU=0 and PERF-002=0 in fps60.ini now? [y/N]", naming only the
rows that are on; `-SetFps60Perf002Off` is the yes for this row; the same backup, one write); `game-settings.ps1 -Fps`
and `build-fps60.ps1` set it, and `game-settings.ps1 -Profile flat` gives the backup's value back (on a monitor the
step-down does what it is meant to).

Bring-up order:
1. Flat screen, headset off, `fps=60`: the game must play normally and
   `fps60.log` must report its rows enabled; check `ffxvr_diag.log` perf lines
   read ~16.7 ms.
2. Headset on at 60; then `fps=90` with Virtual Desktop at 90 Hz (V-Sync off in
   the game's Config page is required above 60).
3. Above 60 the GPU budget matters: 90 fps x 2 eyes at 4K 8x MSAA will not
   hold on a 3080 Ti; lower the game's render resolution/MSAA first.
   `PERF-002=0` in fps60.ini stops the mod stepping the rate down on its own
   (it reads our headset waits as "cannot hold the rate": "PERF-002=0", above).

### Recommended: 1440p at 90 Hz (23 Nov 2026)

Recommended settings, tested on an RTX 3080 Ti (the developer's own):

- the game at **2560x1440**, borderless, the desktop left at 4K: with res-fix (28 Nov 2026) the mod patches the game's
  own crash with a size the display does not list, so no custom resolution is needed (**pending the owner's test**).
  The fallback, if it still crashes at the title: the Windows desktop at 2560x1440 (a custom resolution in NVIDIA Control
  Panel when the monitor does not list it: Display > Change resolution > Customize), or the custom resolution defined
  and the desktop at 4K, switched for each run by `run-ffx.ps1 -Desktop 2560x1440` (desktop-res, below);
- **Virtual Desktop at 90 Hz**, SSW Disabled; **FFX-60fps at `fps=90`**; the game's **V-Sync off**;
- the mod's anti-aliasing **4x** (F8 > View > Graphics & performance, `msaa=4`).

With the game closed, `game-settings.ps1 -Profile vr -Fps 90` writes the game's part (Resolution, ScreenMode) and
`fps=90`, `CFG-MENU=0` and `PERF-002=0` in fps60.ini (backups the first time; `-Profile flat` restores both but keeps
`CFG-MENU=0`).
Every refresh is then a fresh game frame: nothing is reprojected and nothing ghosts. GPU span at 2560x1440 / 4x: about
8.6 ms (15 ms at 4K / 8x), under the 11.1 ms period.

The alternative is 120 Hz with `fps=60` (the section below): it works, but between the game's frames the mod only turns
the last image (stick reprojection), so characters near you can ghost during stick turns while you move (strafing past
an NPC while turning is the worst case). The 19 Oct advice to avoid 90 Hz is about `fps=60` at 90 Hz, where 60 does
not divide into 90; with `fps=90` 90 Hz is the recommendation.

If the frame rate in the headset drops (on 22 Nov only about 90 frames a second at 120 Hz, with xrEndFrame at 6-11 ms
and the GPU idle), open Virtual Desktop's performance overlay: high **Encoding** latency was the cause there, fixed by
changing VD's encoding settings and restarting the headset.

### 60 fps in the headset (settled 19 Oct 2026; for 120 Hz, see above for the recommendation)

The runtime (VDXR) paces frames to whole refresh slots, so the reachable
rates are refresh / N. At 90 Hz that is 90 / 45 / 30 and the mod's PERF-002
measures ~22 ms (45 fps), calls 60 "not held" and drops to 30. **Set Virtual
Desktop to 120 Hz**: 60 fps is then exactly two slots, and with the GPU span
under 16.7 ms PERF-002 holds it (`fps60.log`: "60 fps retry holds").

The GPU span (the `gpu` figure on the status line / `perf:` diag lines, measured
with timestamp queries from the game's first clear to Present) is 11-17 ms in
Besaid village at 3840x2160 with the scene target at 8x MSAA, drawn for both
eyes. The margin is thin. `MSAA=` in `GameSetting.ini` is ignored on the
Fahrenheit launch path (0 and 2 both left the target at 8 samples); AA has to
be changed through `FFX&X-2_LAUNCHER.exe` or, later, by the mod itself.

### GPU-bound scenes: the game's render size and MSAA (7 Nov 2026)

Once the GPU span (the `gpu` figure) passes about **13.5 ms**, the 120 Hz extra
frames that keep stick turns and head motion smooth collapse (60/s down to
6-25/s) and fresh frames reach the headset late. The 6-7 Nov logs had that in
a quarter of all windows (worst: Djose djyt0100/0300/0800, Mushroom Rock Road
kino0200/0300). The game still renders at **3840x2160 with 4x MSAA**
(`msaa=4`) for both eyes, while each eye image is about 2496x1404: the extra
pixels only buy supersampling. Nothing is changed by default; these are the
settings to try, in this order, one at a time:

1. **Game resolution 2560x1440.** With the game and its launcher closed:

       powershell -ExecutionPolicy Bypass -File .\tools\game-settings.ps1 -Profile vr

   **res-fix (28 Nov 2026; pending the owner's test):** the desktop can stay at 4K and the size need not be one the
   display lists. The crash with such a size was the game's own: its Esc menu (built at the title) formats the label of
   the Resolution's entry in the display's mode list into 12 bytes, and an unlisted size has no entry, so the label was
   made from whatever lies before the list and overran the buffer (0xC0000409, no dump). The mod patches that call at
   launch (the log: `res: the Esc menu's resolution label call 0x6FCCFD ... now calls our stub`, and once a session
   `resolution: the game's Resolution 2560x1440 is not in the display's mode list ...` when it steps in). game-settings
   then writes a size up to the desktop's in SM_BORDERLESS (or SM_WINDOW), with a note that it is not listed; SM_FULLSCREEN
   still needs a listed size (it changes the display mode to exactly that size; `-Force` writes it anyway). While the size
   is unlisted, the Esc menu's video page leaves the resolution as it is when you press Apply (the log:
   `resolution: video settings applied while ...`): change it with game-settings.ps1, the game closed.

   **The fallback, if the game still ends at the title** (or runs without the mod): make the display list the size.
   Add it as a custom resolution in NVIDIA Control Panel (Display > Change resolution > Customize) and set the desktop to
   it, or keep the desktop at 4K and let the launch script switch it for each run (desktop-res, 28 Nov 2026):

       powershell -ExecutionPolicy Bypass -File .\tools\game-settings.ps1 -Profile vr -Desktop 2560x1440
       powershell -ExecutionPolicy Bypass -File .\tools\run-ffx.ps1 -Desktop 2560x1440

   `-Desktop` makes game-settings check 2560x1440 against the desktop size run-ffx will set (it must be a mode the display
   lists); `run-ffx.ps1 -Desktop` sets the desktop to it just before the game starts and puts the saved mode back when
   the game has closed. `tools\desktop-res.ps1` does the switch on its own: with no argument it lists the displays,
   their current and saved modes, their scale and every size and refresh rate they offer; `desktop-res.ps1 2560x1440`
   applies one until you press Enter; `-Persist` saves it (Windows Settings' way); `-Restore` puts the saved mode back.
   The switch is temporary: nothing is saved. run-ffx puts the saved mode back itself; and Windows, as observed (it is
   not documented), puts it back when the PowerShell process that made it ends, so a killed script should not leave the
   desktop at 2560x1440 (`desktop-res.ps1 -Restore` if it does). While it is on, Windows uses
   its own scale for 2560x1440 (the one you last chose at that size), and a lock screen, Ctrl+Alt+Del or a UAC prompt
   may end it early (the game then runs on a 4K desktop again: set the desktop by hand for that session).

   It edits `GameSetting.ini` in Documents (a backup is made the first time;
   `-Profile flat` restores it, ScreenMode included). Before res-fix it refused a size
   that was not the desktop's current size: a 2560x1440 game on a 4K desktop crashed at
   startup (0xC0000409, about 5 s in, before any headset start, 22-23 Nov) in
   SM_FULLSCREEN **and in SM_BORDERLESS**; with the desktop at 2560x1440 it ran (the start
   note says `2560x1440 listed`). At the desktop's size it keeps your ScreenMode (SM_BORDERLESS if
   the file has none); `-ScreenMode auto|fullscreen|borderless|window` picks another.
   `-Fps 90` also sets `fps=90` in FFX-60fps's fps60.ini (only that line; a backup the
   first time). A refusal writes nothing. If you miss the 4K sharpness, use
   `-Width 2880 -Height 1620` (or 3200x1800; the desktop at that size first). Check in F8 (hover the frame / GPU
   line at the top) that the text says `game renders 2560x1440`: if it still says 3840x2160, this launch path does
   not read `Resolution=` (as it ignores `MSAA=`), so set it in the game's
   launcher (`FFX&X-2_LAUNCHER.exe`) instead. The headset's eye image stays
   2496x1404, so no low-resolution warning should appear.
2. **Then `msaa=2`** (F8 > View > Graphics & performance > Anti-aliasing "2x";
   or `msaa=2` in the settings file). It takes effect when the game next creates its
   scene targets (F8 shows `next scene` beside it until then; at the latest the
   next start). Edges alias a little more.
3. Optional comparisons, only to measure: the texture pack off (same spot),
   and `cull_scene=0` ("Draw the whole scene (fixes edge pop-in; costs GPU)" off: cheaper, but scenery the
   authored camera does not see can disappear when you look around).

**What to read** (F8: the frame / GPU / VRAM line at the top of the window;
hover it for the full text, whose second line is the GPU budget, updated every
second with 10 s windows; "Over the knee" also shows as a warning): `GPU budget: span X ms (max Y) against the ~13.5 ms knee`
(`OVER` when above), `extra frames N/s` (60/s at 120 Hz with fps=60 is
ideal), `dropped (slots repeated) N/s` (should be near 0) and `fresh frames
late N%`. Compare the same spots before and after: the djyt0300 entrance,
djyt0100, kino0300 near the bridge. The `perf:` and `sr:` lines in
`ffxvr_diag.log` carry the same numbers. Expected with 2560x1440: a span of
about 6-9 ms in the field (perf-plan S1).

### Measuring the GPU: phases, the eye-2 test, the busy-GPU gate (perf-gpu, 22 Nov 2026)

Three measurements for the GPU-bound case (design-notes "GPU phase timers, the eye-2 test and
the busy-GPU gate"):

- **GPU phases** (developer mode, `diag_verbose=1`, nothing to set): every `perf:` line ends with
  `gpu phases (...)`: avg/max ms over the line's window for shadows+pre, scene, post, ui, the
  mod's work after Present, the whole frame, and the gap to the next frame. Each label in the line
  says what it spans. Every phase holds both eyes (eye 2 is re-issued draw by draw); eye 2's own
  cost is the next item's. Off (`diag_verbose=0`) the timers make no query at all.
- **"Measure: eye 2 off for 5 s"** (Developer > Rendering > GPU timing, the eye-2 test and the
  busy-GPU gate): 3 s with eye 2, 5 s without its re-issue (both eyes see eye 1's image, so the
  view goes flat), 3 s with it again, then one `perf: eye-2 test ...` line: the GPU span (and, in
  developer mode, every phase) with and without eye 2. It starts only in the 3D headset view;
  frames that are not 3D (a screen, a battle transition) keep eye 2 and are left out of the
  measurement; it turns eye 2 back on by itself, and stops early if the session ends or the
  slow-GPU guard starts an episode.
- **`sr_skip_busy`** (Developer tab, same group; 0 off, 1 log only, 2 on; default **1** in this
  test build): before a stick-reprojection extra frame the mod asks, without waiting, whether the
  GPU has finished the last game frame. 1 sends every extra and adds the counts to the `sr:` line
  (`busy-GPU gate`: would skip, skipped, and the xrEndFrame time of extras sent with the GPU busy
  against those sent with it done); 2 skips that slot instead of blocking the render thread in
  xrEndFrame (the runtime repeats the last frame there).

For a settings comparison at 4K, change the mod's anti-aliasing (F8 > View > Graphics &
performance > Anti-aliasing 4x, then 2x; `msaa`) and run the eye-2 test once at each. The game's
render size is step 1 above (2560x1440; the desktop at 4K with res-fix, or at 2560x1440).

### When the custom resolution does not stay

A 2560x1440 mode that the monitor does not list itself exists only as a custom resolution, and the game (and
`run-ffx.ps1 -Desktop`, and `game-settings.ps1`) can use it only while the display lists it. `desktop-res.ps1` with no
argument shows whether it does; `desktop-res.ps1 2560x1440` says so, with the steps below, when it does not.

**NVIDIA Control Panel** (Display > Change resolution > Customize > "Enable resolutions not exposed by the display" >
Create Custom Resolution: 2560 x 1440 at your monitor's rate, Test, save it). The driver keeps it in the registry for that
monitor, so it survives a restart, and the desktop can stay at 4K while it is defined. It can still disappear:
- a driver update, above all a clean install ("Perform a clean installation", or DDU), starts with no custom resolutions;
- another port, cable, adapter, dock or KVM can make the monitor a different one to the driver (its EDID or connection
  changed), and the custom resolution belongs to the old one;
- with DSR on (Manage 3D settings > DSR - Factors), custom resolutions may not be offered at all.
Adding it back takes a minute. After a driver update, run `desktop-res.ps1` once before the game.

**CRU (Custom Resolution Utility, ToastyX; free, monitortests.com)** is the other way, and it works with any GPU: it adds
the size to the monitor's EDID override in the registry, which Windows reads before any driver, so a driver update or
a clean install keeps it. Add 2560x1440 under the monitor's "Detailed resolutions" (or "Standard resolutions"), then run
CRU's `restart64.exe` (or restart Windows) and check that `desktop-res.ps1` lists it. It is tied to that monitor and port as
well, and CRU's `reset-all.exe` removes every override it made. Use one of the two, not both for the same size.

## Settings (Fahrenheit's global state file)

**Change settings in F8.** They are saved in Fahrenheit's global state file for the
mod, `fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule` (a text file without an
extension: Fahrenheit 1.0 asks mods to keep their data there, not in files of their
own). It holds the same `key=value` text `ffxvr.ini` held up to 0.1.0-alpha.2, under a
`[settings]` line; a later `[section]` is for data of later versions and is kept as it
is. The mod writes the file whenever something changes, and reads it back within a
second if it changes on disk. Edit it by hand only with the game closed: while the game
runs Fahrenheit holds it open, so it cannot be deleted or renamed then, and most editors
cannot save it.

- **Moved from `ffxvr.ini`.** At the first start of 0.2.0-alpha.1, when the state file has
  no settings and `fahrenheit\mods\ffxvr\ffxvr.ini` exists, the mod copies the ini's text
  in once, reads it back, then renames the ini to `ffxvr.ini.migrated` (never deleted, never
  read again); one line in `FFXVR.FFXVRModule.log` and in `ffxvr_diag.log` says so. If both
  have settings later, the state file wins and the ini is ignored (one log line a start).
- **Back to the defaults:** with the game closed, delete or rename the state file. The
  installer, an update and `install-mod.ps1 -Uninstall` (with or without `-Purge`) never
  touch it.
- **Damaged:** a file with NUL bytes in it, or with no setting, comment or section at all,
  is kept as `FFXVR.FFXVRModule.bad` (or `.bad-<time>`) next to it and the defaults are
  used; F8 shows an amber line about it for that session.
- `Check setup.cmd` says where the settings are, how many keys, and whether the ini was
  moved; `tools\set-logging.ps1` edits whichever file the mod will read at its next start.

Launch-only keys: `headset_autostart` (start XR at the
first 3D frame), `start_view` (0 seat, 1 first person, 3 third person, 2
diorama), `overlay_at_start` (0 = no mod window until F8). `menu_tab` is the
F8 tab last selected; `vr_menu_*` place the menu panel in the headset and set its
pointer (below). `hands_dev=1` adds the old bone-hands tools to the
Developer tab's First person & body group. Every player-facing key, with its
default and its F8 label, is listed in "Settings reference" at the end of this
file.

**Defaults and existing settings.** The file holds every key, so a build with a new
default changes nothing for a player who already has settings: the value in
the file wins. Only a fresh install (no settings yet), or a key the file lacks, gets
the code's default. Release 0.1.0-alpha.1 changed these defaults: `vr_hands` 0 -> 1
(VR hands on), `od_gest_auron` 0 -> 2 ("strike the targets"), `od_targets_dist2` 0.50 -> 0.76,
`od_targets_size` 1 -> 1.6, `od_targets_time` 1 -> 2, `battle_transition` 2 -> 1 ("head-locked"),
`hd_cluster_cache` 0 -> 1. An upgrading player keeps `vr_hands=0` until he ticks F8 > Hands >
"VR hands: your own hands at the controllers" (`packaging/install-mod.ps1` says so
when it finds the old value) or deletes the settings file with the game closed. `ini_rev`
stayed 2 then: no value was migrated. `ini_rev` 3 (the cinema grab) adds one thing to older settings, once:
`vr_hands_views` + 16, the hands on the 3D cinema screen (a choice no older file could hold).

## The F8 menu

F8 shows or hides the mod's window (F7 is Fahrenheit's own). In the headset with
the Quest controllers, the left grip held + a press of the left menu button does
the same (`vr_menu_chord=1`; below). Its top lines
stay in view: **Headset** (the VR view, this session), **Recentre** (Home), the
headset's status in one line (hover it for the whole text), the frame / GPU /
VRAM line (hover it for the full performance text), the version, and warnings
only while there is one. **Developer** sits on the right of the first line.
Below, one tab bar; the selected tab is remembered (`menu_tab`; the Developer
tab is not: a launch with it saved opens View):

| Tab | Sections |
| --- | --- |
| View | Starting (start in the headset, start in, open this menu at start); View (seat / first person / third person / diorama, the 3D cinema screen on / off, its depth and where its text goes, world size, lean, seat view, field of view, the camera's tilt, seat height / forward); Third person & diorama; First person (your body, your body in battle, eye height or the eye's offset from the head with its smoothing, your own shadow, steady view during scripted moves, riding); Comfort (camera cuts, pans, blink when the view jumps); Panels (the floating panel and its distance / size / height / tilt, in front of nearby objects, darken behind it, the flashback filter, painted rooms, mod menus in the headset, the save screen on the big screen, menu text size); Graphics & performance (collapsed: shadows, culling, anti-aliasing, water trails, heat shimmer) |
| Controls | Controllers (the gamepad, rumble with test buttons, quick grip squeeze, Virtual Desktop's chord, the save screen); Turning (with extra-smooth turning); Moving; Grab the world; Menu panel (in the headset: on / off, distance, height, size, **Bring it here**, the pointer's hand and ticks); Help (hover it: every key and chord) |
| Battle | Battle view (incl. when characters swap, face the enemies); Characters and effects (the battle camera's hides, spell effects aimed at your eyes); Battle start effect; Target cursor; Blitzball; 3D damage numbers (experimental) |
| Overdrives | Gestures (Lulu, Tidus, Auron's Bushido, buzz, guides, **Overdrives always ready**); Bushido targets (Practice targets, the layout, more time, art) |
| Movies | 3D movies; Big screen (2D scenes, menus, movies: when, size, distance); 3D cinema screen (incl. grabbing it and where its text goes) |
| Hands | VR hands (on by default since 0.1.0-alpha.1), with a **Fix it** button when the hands cannot show because your body is shown; the hand model; the views; gestures (tap to press action); the cloister spheres (grab, carried sphere, fast grab); fine tune |
| Developer | only in developer mode: everything the old Debug section held, in eight groups (Logging & status, Camera & stereo, Rendering, First person & body, Battle internals, Loading, Inspect, Captures) |

Every tooltip ends with the setting's ini key (`not saved` for a control that
lasts the session). A small amber `experimental` marks the experimental
items, which come last in their tab; `next launch` appears beside a setting
that is saved now but needs the next launch (its hook is installed at launch),
and the header counts them.

**In the headset the menu is a panel fixed in the room** (`vr_menu_panel=1`, the
default, with "Show mod menus in the headset" on). F8 opens it about 1 m ahead of
your eyes and 0.15 m below them, upright and facing you, about 0.53 x 0.53 m
(one line of text about 0.9 degrees tall). It opens where you left it if that is
within 50 degrees of where you look and 3 m; otherwise in front of you. Home, the
headset's recentre and **Bring here** (in the header, and **Bring it here** in
Controls > Menu panel) put it in front again. On the TV the same window sits at
the right edge of the screen at a fixed size, without a title bar (F8 closes it);
the flat window keeps its own place and size for when the headset is off. Its
tooltips appear under the item, on the panel. A row of settings too wide for the
window continues on the next line (in the flat window too, when you make it
narrow); anything still wider than the window (a long developer readout) can be
scrolled to sideways with the scrollbar at the bottom of the tab (point at it and
drag it with the trigger, as you drag a slider). The panel stays up during movies.
During a Bushido targets round (Practice targets, or Auron's overdrive with the
targets) it slides aside until it is clear of the targets (about 53 degrees at the
default layout and size), then comes back; if that would be more than 60 degrees
(a large panel) it hides for the round instead.

- **Open and close it from the controller:** hold the left grip, then press the
  left menu button (the game's Start): the window opens or closes as with F8, with
  two short buzzes on the left hand when it opens and one longer when it closes. The
  grip must be held for a moment first (about 150 ms): a squeeze and a press
  together, or the button first, are a plain Start as before (it pauses). The
  chord's press never reaches the game or Fahrenheit's menus (no pause), nor the
  button until you let go; the chord's grip makes no quick-squeeze L1 and moves
  nothing in the seat or diorama view (a grab it had begun is undone, as for a quick
  squeeze; a longer grab just stops where it is). With the right grip held too, the
  button stays Start, so Fahrenheit's both-grips + Start soft reset works as before.
  Only with the headset on and the controllers as the gamepad (`vrpad=1`); Controls
  > Menu panel > "Left grip + left menu button opens or closes this menu" turns it
  off (`vr_menu_chord`). **Virtual Desktop owns long presses and double taps of
  the left menu button** (it reads the button on the headset, before the game or
  the mod see it), so the mod uses the grip chord instead of a long press.
- **Point at it:** each controller's ray shows as a thin beam while it is near
  the panel, with a dot where it meets it (amber while pressed). The trigger is the
  mouse's left button (pressed from 30/255 of its travel, let go below 20/255), the
  stick scrolls (up and down). Either hand points (`vr_menu_hand=0`: the one that
  arrives last, or pulls its trigger on it, takes over; the other's beam is faint);
  `vr_menu_hand=1` / `2` keeps it to the right / left. Ticks on each new item under
  the pointer and a buzz on a click (`vr_menu_haptics=1`). The OS cursor follows the
  pointer on the TV; when the pointer leaves, the cursor goes back where it was
  before (or to the screen's left edge, if that was on this menu) and the game has
  its input again a few frames later. The real mouse works whenever no controller
  points at the panel. A ray comes onto the panel at its edge and leaves it 1.5 cm
  past it, so a ray resting on the border does not flicker; a slider drag survives
  a frame or two in which the panel is not shown.
- While a controller points at the panel, its trigger and stick reach nothing else
  (not the game, not the stick turning, chords, the hands tap or the ImGui pad feed);
  a trigger pressed on the panel stays the panel's until it is released, even if the
  ray leaves it, and a stick until it is back in the middle. While the pointer is on
  the panel, Fahrenheit also holds back the game's whole input (ImGui wants the
  mouse), as it does for the real mouse. Clicking the window gives it the focus,
  which holds the game's input too (Fahrenheit's rule, as with the mouse): pull a
  trigger while pointing away from the panel and the focus goes, so the game moves
  again (that pull is the game's; not with `imgui_vrpad=2`, where the controllers
  navigate the menus and the focus is theirs). In battle with the panel open, a
  controller resting in your lap and tilted a little up can already point at it,
  which holds the game: close F8 for battle, or keep the pointer to one hand
  (`vr_menu_hand`).
- **Move it:** squeeze a grip while that controller's ray is on the panel (the beam
  ends on it) or the controller touches it (within 15 cm), anywhere on the panel.
  It follows the hand; let go and it stays. It always turns to face you and stays
  0.4 to 2.5 m from your eyes.
- **Resize it:** hold it with both grips and move the hands apart or together
  (0.6x to 2x). Nothing re-flows; the text just grows or shrinks.
- While a grip holds the panel it does nothing else: no world grab, no quick
  squeeze (LB / RB), no grip chord, no hands tap (at every frame the headset shows,
  stickrep's extra frames included). The holding hand's fingers stay curled. A
  grip pressed away from the panel works as before. No new grab starts, and a held
  one stops moving the panel, while a Bushido targets round is up; the pointer does
  not catch the panel while it is aside or hidden either.
- Letting go writes `vr_menu_distance` (0.4..2.5 m, 1.0), `vr_menu_height`
  (-0.6..0.3 m against eye height, -0.15) and `vr_menu_scale` (0.6..2, 1.0), so
  the next open uses them. `vr_menu_panel=0` puts the menu back on the
  head-locked layer with Fahrenheit's menus, as before.
- The window's own drawing goes to the panel only: the head-locked layer keeps
  everything else whole (F7, the save screen, the title's mod list, other mods'
  windows) and is not shown at all while F8 is the only thing open. Without head
  tracking the window falls back to the head-locked layer at the TV's place.
  Stick navigation (`imgui_vrpad=2`) and the mouse still work too.
- `ffxvr_diag.log`: `menu panel:` lines when its capture is made, when it is placed
  or let go; with developer mode, a `panel:` line every 10 s (size, scale,
  distance, the draws routed to it, misses, which should stay 0) and, while the
  pointer is used, a `panel: pointer` line (frames fed, clicks, the owner). The
  first use logs `menu pointer:` lines (the hand, and how the mouse is fed). The panel's 1536 x 1536 swapchain is made the first time it
  opens in a session (`xr: menu panel 6 swapchain`), and the session start logs
  the runtime's layer limit.

**The diorama in battle** (Battle > Battle view, `battle_anchor`, default 1): the diorama is a table centred on the
fight: the party members on the field (the game's own field roster: three characters, or the aeon during a summon) and
the enemies that are in the battle, shown and alive. The members on the bench do not count: the game keeps them at one
spot about 3000 units from the arena, which used to drag the table metres away from the fight with a party of more
than three. A party member more than 400 units from the others (someone still on his way in) and an enemy more than
1500 units from the party are left out as well; if every enemy is that far from a party of one or two, it is the
party that is not in place yet (an aeon before it arrives) and the table waits. The table's centre is never more than 150 units from the party, so
in a fight against far enemies it stays by the party. **The table holds still**: it does not follow a character who runs in
to attack; it moves only after someone joins or leaves the fight (a kill, a swap, a summon) once the fight stands
still again, or when the fight's centre has been more than 40 units away for a second, and then it glides over about
half a second. While the battle loads or ends it stays where it is. `battle_anchor_smooth_ms` (default 0) still adds
its own lag on top if set.
**Start each battle from the default view** (`battle_view_reset`, default 1): a battle seen in the diorama starts at
the default distance, height, tilt and size, looking from the party toward the enemies, whatever the view was moved to
on the field or in the battle before. What you move during a battle stays for that battle; when it ends, the field's
own view (offset, size, tilt and heading) is put back as you left it. If you change the view mode during the battle,
the field's view is not put back (each mode starts from its defaults, as always). `0` keeps the view as it was left.
F8 > Developer > Logging & status > "Battle, overdrives and rendering" has the line `battle diorama: combatants N
counted (P party + M monsters), D dropped` with the reasons and what the table is doing; with developer mode or the
battle research log on, `ffxvr_diag.log` gets a `diorama: battle anchor` line at each battle's first centre and
whenever the set changes (every candidate, its position, and whether it was counted, benched, hidden, dead or an
outlier).

**Your body in a first-person battle** (View > First person > "Your body in battle", `fp_battle_hide`): `1`, the
default, hides only the draws of your own character's model (found by the model's index buffers, as on the field), so
an aeon or a party member who comes close is never hidden with you; while the model cannot be read yet, or until one of
its draws has been seen, the distance rule is used (your weapon is treated as before either way). `0` is the old rule: every character draw at the eyes' anchor is
hidden. Nothing is hidden in the diorama or in third person either way. During a summon the eyes are the summoner's, so
the aeon is always another character.

**The battle research log** (Developer > Inspect > "Battle research log", `diag_battle`, default 0): in battles,
`ffxvr_diag.log` gets a `cmd:` line per executed command (who, the command's id and name, its kind, its targets; a swap
and a summon too, and a line when the field roster changes), a `vis:` line for every change of a character's visibility
(the game's visible flag and its four votes, the character's hide byte, with who is acting; in a first-person battle also
a `NO DRAWS` line for a character the game shows but nothing draws), `fx:` lines per spell effect
(the magic id, the game's effect matrices beside the eyes' views once the effect's draws are on screen, draw counts) and, in a first-person battle, `body
hide: BATTLE` lines (the rule in use, the keys, what matched). It reads only. While it is on, one detour sits on the
game's command parser (it always runs the game's own function); it is inserted the first frame the key is on and is
never installed by developer mode alone or by `tools\set-logging.ps1 -Profile Verbose` (which leaves `diag_battle` as it
is; `-Profile Release` turns it off). **Log the command table** beside it writes every command, item and
monster-command id with its name once (`cmdtab:` lines). To record a case for a bug report: tick it, play the action
(once in first person, once in the diorama), untick it, send `ffxvr_diag.log`.

**Characters the game's battle camera hides** (Battle > Characters and effects, `battle_cam_hide`, default 0): the
game's battle camera hides one character for about a second during some actions (the target of Armor Break, the party
member beside an attacker: the one its camera would sit in; also everyone but the caster for some spells, such as an
enemy's Thundara or Yuna's Pray). `0`, "keep them shown": while a battle is drawn in the headset in first person, third
person or the diorama (in 3D, not on the big screen or the 3D cinema screen, where you look through the game's own
camera) those hides are skipped, so every character stays visible; anything else the game
hides stays hidden (a spell's fade such as Holy's, a defeated enemy, party members off the field), and in first person
your own body is hidden by the mod as before. `1`, "hide them, as the game does": the game's own behaviour (also what the
seat view always gets: there you look through the game's own camera). With `0` one detour is inserted on the game's visibility setter the first time a
battle is drawn that way; `ffxvr_diag.log` gets a `vis:` line per skipped hide while the battle research log is on.

**Characters a spell draws by itself** (Battle > Characters and effects, `late_3d_layer`, default 1): Holy, and
probably other spells, overdrives and aeon attacks, draw one character a second time, alone, after the rest of the
picture is finished, and then draw their effects over it. `1`, "in 3D": that character and those effects stay in the 3D
view and the battle menus stay on their panel. `0`, "on the menu panel, as before": the old behaviour, where the
character lands flat on the menu panel and the spell's effects and the battle menus are not shown for that part of the
spell; pick it if a spell looks wrong with "in 3D", and send `ffxvr_diag.log`. It acts only in battles. The log has one
`late3d:` line per spell per battle (an `fx:` line with the battle research log on), counts in the 10 s `ui:` line
(developer mode), and the session's first such frame writes one frame census to `ffxvr_frame_auto.log`. A battle
without such a spell should leave those counts at 0. If the battle menus ever leave their panel with "in 3D", the log
has a `late3d: ... SUSPECT` line (and `SUSPECT` in the `ui:` line): pick "on the menu panel, as before" and send the log.

**Aim spell effects at your eyes** (Battle > Characters and effects, `fx_face_eyes`, default 0, experimental): the game
builds its effect sprites (glows, sparks, beams) facing its own battle camera, which in the headset usually looks
somewhere else, so they can look flat or squashed. Ticked: in a battle drawn in the headset in first person or the
diorama they are built facing your head instead (the same for both eyes, level). To compare, cast the same spell with the
box unticked and ticked. If an effect looks wrong or sits in the wrong place with it ticked, untick it and send
`ffxvr_diag.log` (with the battle research log on it has an `fx:` line per effect saying how many of its parts were
re-aimed, and whether the effect took the game's camera by a route the box does not cover: such an effect can sit in
the wrong place; that count needs one more hook, on the game's camera-copy function, which is installed only while both
this box and the battle research log are on, and then stays until the game closes: normal play with the box ticked does
not carry it). With the battle research log on, the first effect that has scene draws without an eye image also writes
one frame census to `ffxvr_frame_auto.log` (Holy did, before `late_3d_layer`: those draws were the battle menus).

**Weapon in your hand** (Battle > Weapons, `weapon_hands`, default 1; weapon-hands, 28 Nov 2026): in a battle in first
person the character you look through holds his own weapon in your right controller, at its true size, while he stands
in place (idle, guarding, casting, using an item, taking a hit), and his armour's model (the piece on his other arm) in
your left controller (`weapon_hands_armour`, default 1). For his attacks, moves, skills and overdrives, Wakka's throw and
Lulu's doll the game's animation takes them back, blended over 0.15 s, and they return when he is back on his spot (a
dodge lets go too). The Weapon command keeps the weapon in your hand: the old one fades out there and the new one fades in.
`weapon_hands_od` (default 1): with Tidus's swing for Swordplay or Auron's strike the targets on, his sword stays in your
right hand from the start of that overdrive through its input window, while the sword is drawn there the right hand's
glowing blade is not (its trail follows the sword's tip); the game takes it back when the window closes (Auron's over
0.35 s). **Swing your sword** (`weapon_hands_od_sword`, default 1; od-sword, 13 Dec 2026, as changed on 19 Dec): through that hold the sword
keeps its grip, exactly as in the rest of the battle (nothing changes its angle when the bar or the targets appear), and
that sword, from the weapon's root along its blade out to its tip, is what swings for Swordplay
(measured 60 cm out along it, so a flick of the wrist counts; a slow turn to look at it, half a second or slower, does not) and what cuts Bushido's
targets (the left hand keeps its glowing blade; the blade pitch does not apply to the sword). The tip is the grip's blade value (the 7th number of
`weapon_grip_<name>`: the tip's distance from the weapon's root, 100 cm for Tidus and 120 cm for Auron by default). With
it off the sword is held the same, Tidus's swing is measured at the hand and Auron's targets are cut by the old glowing
blade's line (straight out of the grip, its reach and pitch), which is not drawn under the sword (its faint cyan trail
still sweeps along that line when you swing). "Show the line the hits
are measured on" (this session only) draws the measured line, thin and pink: it should lie on the blade. The VR hands
need not be on (`vr_hands` 0 works too; battles show none). Each
character's grip (where the weapon sits in the controller) is a guess for now, tuned in F8 > Developer > Weapons for the
character you look through (`weapon_grip_<name>` and `armour_grip_<name>`, saved at once); "write this character's
grips to the log" puts both lines in `ffxvr_diag.log`. The panel's "hide the matched weapon and armour draws instead"
(this session only) is the identification test: whenever the weapon would be in your hand, its draws vanish at the
game's hand instead, so a piece still drawn is one that was not matched (the panel's state line says "identification test
ON" while it is ticked, and the `wpnh:` line counts the hidden draws). With `diag_battle` or `diag_weapon` on, `ffxvr_diag.log` gets one
`wpnh:` line per battle (the time in the hand, the hand-backs and why, the key sets built, the draws moved) and one
`wpnh: ... overdrive hold` line per Swordplay or Bushido held (the frames the sword was drawn in the hand, and the line
the hits were measured on).

**Developer mode is `diag_verbose`.** Ticking **Developer** shows the
Developer tab at once and turns on the verbose log: the periodic lines in
`ffxvr_diag.log` (up to 64 MB a session instead of 4), the camera trace and
Ctrl+F9 dumps, and the developer's automatic captures (one frame census at the
first battle frame in the headset, up to 3 slow-GPU dumps instead of 1, the
overdrive log, the per-movie FMV lines); unticking hides the tab and stops
them. It applies at once and is saved; only the camera trace's fresh file
starts at the next launch. Once raised, the log cap stays at 64 MB until the
next start, so unticking never closes a log that has grown past 4 MB. While
the Developer tab is the selected one (after a click on it this session), the
native diagnostics stay armed, as the old Debug header did. With Developer off,
the header names any session-only developer tool that is still running (F10
slow motion, the F11 UI highlight, a hidden draw range, a frozen game camera,
eye 2 rendered without the headset, a lifted bone) and offers **clear**. A release install (`tools\set-logging.ps1 -Profile
Release`) has it off. With it off, the header says when a developer-only key
was left away from its default in the settings.

## Controls (Quest controllers only)

Two pictures show every button and every chord (the `.svg` sources are beside them in `docs/img/`; both `.png` files
are in the release zip):

![The controllers: what every button does](img/controls.png)

![The chords and gestures the mod adds](img/controls-chords.png)

The Quest controllers are the gamepad (`vrpad=1`), merged with an Xbox pad if one is connected (buttons OR, the stick
pushed further wins). Mapping: right A / B = A / B, left X / Y = X / Y, triggers = LT / RT, grips = LB / RB (below), left
menu = Start (with the left grip already held: the mod's window opens or closes instead, as F8; see the F8 menu. Virtual Desktop reads this button on the headset itself: a long press or a double tap is its own menu, whatever the mod does), left stick click = Back, right stick click = R3, sticks = sticks.
The triggers count as pressed from about 12 % of their travel (30 / 255, XInput's standard threshold) and as let go below
about 8 %, so a finger resting on a trigger presses nothing; a very light half-pull does not register.

| Where | Grips | Left stick |
|---|---|---|
| Field, first / third person | LB / RB at once (holdable: the main menu's character pages) | walks relative to where you look |
| Field, seat / diorama | a held grip grabs the world; a **quick squeeze** (released within 300 ms, the hand still) is LB / RB and the world does not move | seat: as the game's camera; diorama: relative to where you look |
| Battle, every view | a **quick squeeze** is LB / RB (left: open the switch list, next in it; right: one CTB row back); a held grip is the chord modifier (and the grab in the diorama) | raw, as a gamepad (menus, targets; left = Overdrive, right = Weapon / Armor / Escape) |
| Field menus, shops, choice boxes, the sphere grid | LB / RB at once (a quick squeeze if the seat / diorama stays in 3D behind them) | raw |
| Fahrenheit's save / load screen | page the list | moves the highlight; A loads / saves, B backs out, triggers jump to the ends |
| The 3D cinema screen up (not blitzball or a menu; `stereo_screen_grab`) | a held grip holds the screen (both grips: resize); a **quick squeeze** is LB / RB at its release; a squeeze that moved the screen sends nothing | the holding hand's stick moves the screen and never reaches the game (until centred again) |

Battle: Y = Defend, right trigger held = scroll the turn order forward, left trigger = previous in the switch list. Chords
(never reach the game): right grip + right stick click = the next view, right grip + left stick click = the 3D cinema
screen on / off (keyboard: Delete; see "Movies > 3D cinema screen" below), left grip + right stick click = the next
party member's view (battle), left grip + left stick click = reset the view, left grip held + left menu button = the F8
menu (see "The F8 menu"), both stick clicks = Virtual Desktop's overlay (the game gets neither Back nor R3). Gestures: a
held grip grabs the world in the seat and diorama views (both grips: pan,
turn, tilt and scale; in third person both grips set the follow distance); in first person in the field, with VR hands,
a grip squeezed and that hand pushed forward about 10 cm presses confirm ("tap to press action", F8 > Hands >
gestures; README, "VR hands and your own hands"); in Djose's cloister a grip squeezed at a labelled sphere or socket
takes or places the sphere (below); on the F8 menu's panel the trigger clicks and the stick scrolls; on the 3D cinema
screen a held grip and that hand's stick up / down move the screen farther / nearer, both grips held and the hands moved
apart / together make it bigger / smaller (see "Movies > 3D cinema screen"). Overdrive inputs: a pad and the controllers' buttons always work; F8 > Overdrives has the
gesture options: Lulu's circles, Tidus's swing, and "Auron's Bushido:" off / strike the targets / slashes and punches (experimental) (the d-pad
arrows appear on the left, A / B / X / Y and L1 / R1 on the right; cut the big plate with either hand along its sliding chevrons:
A down, B right, X left, Y up as on an Xbox pad, L1 left, R1 right; each plate shows only its big arrow, and "Show the button
letter" adds the letter at the rim; "Hide the game's Bushido row", on by default and applied from the next launch, hides the game's
2D button row while the targets are up, keeping the timer). "Practice targets" (F8 > Overdrives > Bushido targets, headset on, no battle
needed) lets you try the targets and set the blade angle, distance, height, size and spacing first; "More time for Bushido" (1-3x) slows the
game's input timer while the targets window is open, if the time is too short. "Overdrives always ready" (F8 >
Overdrives > Gestures, every player, not saved) sets the game's own debug flag in each battle while ticked, so any
overdrive can be practised at once; the flag is cleared at each battle's end and when unticked, and while it is on
the gauge is not spent (a save made then keeps a full gauge). The targets can be textured medallions from the optional art download
(`ffxvr-target-art-<version>.zip`, AI-generated; extract it into the folder the mod's zip was extracted to, so its `mod\ffxvr\art\` merges with the mod's, then run
`tools\install-mod.ps1`) or a pack you make yourself
(docs/design-notes.md, "Bushido target art (local pack)"). The same zip can carry the overdrive bar art: with it, and with
the guides near your hands on, Tidus's Swordplay bar (with "Tidus: swing for Swordplay" ticked) is drawn ornate, and so is
Lulu's Fury countdown (the game's time left; without the zip, a plain one); Fury's hit count ("x5", the spells it
will cast) sits at the countdown's right end either way. "Hide the game's Swordplay bar" and "Hide the game's Fury window",
on by default and applied from the next launch, hide the game's own Swordplay bar and Fury window while ours are up (the
timer stays). Make your own
with `tools\target-art\bar_art.py` (docs/design-notes.md, "Overdrive bar art (local pack)").

Keys (F8 > Controls): `move_remap_walk_only` (1; 0 = the stick is rotated in every first-person view, the old
behaviour), `grip_lbrb` (1 = quick squeeze in battle and the seat / diorama; 0 = LB / RB at once everywhere, the old
behaviour; 2 = quick squeeze everywhere), `grip_tap_ms` (300, 150..500), `grip_tap_press_ms` (0: the LB / RB press lasts 2
game polls, one turn-order row; raise it, e.g. 100, if a squeeze is ever missed; at most 150, as a longer press trips the
game's key repeat), `vd_overlay_mask` (1: also delays Back
and R3 by 80 ms, so the chord is seen first), `imgui_vrpad` (1 = the Quest controllers in Fahrenheit's save screen; 0 =
off, also not installed at the next launch; 2 = in every ImGui window, Start and Back too, so both grips + menu is
Fahrenheit's soft reset, a game over in battle), `imgui_vrpad_strict` (0; 1 = do not install when the game's XInput
import resolves into ImGui's XInput DLL), `vr_pad_first` (1: when another game controller is registered, such as a pad
without Steam Input, vJoy or a SpaceMouse, the VR controllers are put at the game's pad slot 0 while they are live; 0 = the
game's own order, for a pad you want to keep as the game's pad in the headset; F8 > Developer > Logging & status > Headset
and controllers). The save screen's line in `ffxvr_diag.log` starts
with `imgui pad:`; quick squeezes log `grips:` lines; the pad order logs `xipad:` and `input:` lines.

### Cloister spheres with your hands (F8 > Hands)

In a Cloister of Trials (Djose for now), in first person with the VR hands on: a label names the sphere or socket a hand
comes near, and a squeeze of that hand's grip takes or places the sphere, the game's prompt answered for you.

- **The labels** fade in from about 0.6 m and are clear at the 0.30 m grab reach: "Take ...", "Insert ...", "Hands
  full", "Empty recess", and "Step closer" when the game would not choose that sphere or socket from where you stand
  (walk nearer, or stand still, and it changes). A note at the hand says what happened ("Picked up ...", "Inserted
  ...").
- **The grab** is the game's own interaction: one A, then each line of its prompt answered when the game is ready for
  it, with the prompt hidden in the headset meanwhile. It matches the prompts' English text: in another language the
  grip presses A once and the prompt shows as usual. Anything unexpected (your own button, a timeout) stops it and the
  prompt shows for you to answer.
- **Not covered yet:** the Destruction Sphere's place in Djose, and every other cloister (Besaid, Kilika, Macalania,
  Bevelle, Zanarkand): use the A button there, as in the flat game. The A button works everywhere as always.
- F8 > Hands: "Grab spheres with your hands (Cloisters of Trials)", "Carried sphere in your hand", "Fast sphere grab"
  with its "speed" slider, "Sphere straight to and from your hand".

Keys: `sphere_hands` (1: the labels and the grip grab), `sphere_carry` (1: the carried sphere is drawn in your palm),
`sphere_carry_seq` (1: during a grip-started grab the sphere is in your palm from the moment the game shows it, and stays
there on a place until it is in the socket, instead of following the game's hand animation; 0 = in the palm only while you
have control), `sphere_fast` (1: during a grip-started grab the game runs faster until you have control again, so its
animation and pauses pass quickly; never for the A button, 3 s at most, and it ends the moment anything interrupts the
grab), `sphere_fast_factor` (6, 1..12: how many times faster; 1 = off). `sphere_carry_offset` (Developer) is the sphere's
distance from the palm. Each grab logs `sphere grab:` lines in `ffxvr_diag.log`, the fast part one `sph: fast` line (the
factor, how long, and whether the game took it: "NO EFFECT" means it did not), the palm part `carry:` lines.

### A steady view during scripted moves (F8 > View > First person)

"Steady view during scripted moves" (`fp_event_hold`, default 1) with "slack (units)" (`fp_event_leash`, 12): in first
person, while the game has taken control and moves your character at an interaction (a sphere grab's own walk and camera
cut, for one), the eye holds where you stood instead of being dragged along; it lets go at a camera cut that moves you
past the slack, and glides (or blinks) back when control returns.

### Developer-only research logs

F8 > Developer > Inspect has three log-only switches for features still being worked on, all off by default and never
needed by a player unless asked: "Sphere research log" (`diag_sphere`), "Weapon research log" (`diag_weapon`) and
"Battle research log" (`diag_battle`, above). `tools\set-logging.ps1 -Profile Release` turns all three off; `-Profile
Verbose` leaves them as they are (in a Cloister of Trials the sphere log also runs while any diagnostic is on; it only
reads and installs no hook).

### Developer-only crash last words (`diag_crash_lastwords`)

F8 > Developer > Logging & status > "crash last words" (`diag_crash_lastwords`, default 0, next launch). On, FFX VR installs
handlers of its own at launch: the managed side logs unhandled and first-chance .NET exceptions (`src/managed/crash_log.cs`),
and the native DLL logs a `crash:` line with the stack on its own CRT's fatal paths (invalid parameter, `std::terminate`,
`abort`, pure call; `crash_hooks_install` in `ffxvr_native.cpp`), all into `ffxvr_diag.log`. They were written for one
case stage 0 does not capture (a fail-fast 0xC0000409 at the headset start, crash-1440). Off, none of them is installed:
neither DLL subscribes or sets anything. Fahrenheit's error-reporting guide asks mods not to install exception handlers or
build an error-reporting system of their own, so this is a developer's tool only: `tools\set-logging.ps1 -Profile
Release` turns it off, `-Profile Dev` on, and a player's bug report is Fahrenheit's crash log and dump (`crash\`) and the
session's folder under `logs\`. The setting reaches the native DLL as the value 2 in `ffxvr_log_config`'s first argument, sent
before `ffxvr_init` (which installs the handlers); a change during a session waits for the next launch. Never use
Fahrenheit's `--extdbg` switch in normal play: it turns stage 0's crash reporting off, and upstream gives no help with
errors seen while it is on.

## Texture packs (External File Loader style) under Fahrenheit

**Caution, before installing one.** The Re-Remastered pack caused performance problems in VR on the developer's PC
(an RTX 3080 Ti): it is not recommended unless your hardware is stronger than that. It also needs a lot of disk space:
the Medium (2.5x) pack is 18 GB of loose files once installed (docs/design-notes.md), on top of the downloaded
archive (a large download; the installer extracts into a temporary folder on the game's drive and moves the files, so
no second copy is made there). `-Compress` turns on NTFS compression for the pack's folder: about half the size.
`-Uninstall` removes the pack. The loose files are read synchronously through the file loader, which the design notes
name as the likely main contributor to the long frames at scene loads.

Loose-file texture packs for this game (e.g. HitokageWorshipper's
"Re-Remastered", Nexus mod 244) are written for ffgriever's External File
Loader, which serves files from `data\mods\ffx_data\...` mirroring the VBF.
**Do not install that loader next to Fahrenheit**: Fahrenheit's own
`FhFileLoaderModule` hooks the same game functions and would fight it.
Fahrenheit supports file-only mods: a folder under `fahrenheit\mods\<id>\`
with `<id>.manifest.json` and the files under `efl\x\...`, listed in
`fahrenheit\mods\loadorder`. `efl\x` is the VBF root: `ffx_ps2\...` and
`ffx_data\gamedata\...` side by side, the same tree EFL serves from
`data\mods\`. The file loader indexes each file by its path relative to
`efl\x` and matches the paths the game asks for (`/ffx_ps2/...`,
`/FFX_Data/GameData/...`; `FFX_Data` is `ffx_data`, the lookup ignores case).
The example in Fahrenheit's `fileloader.cs` (`efl\x\FFX_Data\ffx_ps2\...`)
is misleading: that extra level never matches, and a pack installed that way
is silently ignored. The first install here did exactly that.

`tools\install-texture-pack.ps1 -Archive <downloaded .7z> [-Compress]` does
exactly that: extracts with 7-Zip, finds the VBF root in the archive, moves
it into the mod folder, adds the mod to the load order before ffxvr, and can
turn on NTFS compression (about half the size). `-Uninstall` removes it. The
Fahrenheit file-loader log lists every replaced file at launch, which is the
check that the files are being served.

## FMV depth (the converter, stage S1; 3 Nov 2026) - experimental

**Experimental.** (Written at stage S1; the owner has since run the converter on his PC (0.1 took 22 minutes for the US
list) and tuned the relief screen's defaults in the headset (below). From 0.2.0-alpha.1 it is in the player zip.)

`tools\convert-fmv-depth.ps1` makes 8-bit relative depth for every frame of the game's FMVs, for a later
"relief screen" (FMVs shown with depth in VR). It runs **on your own PC, against your own copy**: each video is
streamed out of `data\FFX_Data.vbf` (read only, nothing extracted), decoded by ffmpeg, and run through
Video-Depth-Anything-**Small** (Apache-2.0) on the GPU. Output: one `<name>.fvd` per video (320x180 a frame, 240x180
for the 4:3 clips; format in `tools/fmvdepth/FORMAT.md`), `manifest.json` and `convert.log` in
`<game>\fahrenheit\state\global\ffxvr\fmvdepth\` (since 0.2.0-alpha.2, Fahrenheit's state folder for the mod; an older
version's `<game>\fahrenheit\mods\ffxvr\fmvdepth\` is moved there by the mod at its start, or by the converter first, and
read where it is until then). With F8 > Movies > `Movies in 3D (needs the depth pack)` (ini `fmv_depth=1`,
off by default; `fmv_depth_amount`, `fmv_depth_range`, `fmv_depth_pop`, `fmv_depth_grid`, `fmv_depth_soften`, `fmv_depth_smooth`, `fmv_depth_flat_subs`) a converted FMV plays on the virtual screen with real depth in
the headset (stage S3, design-notes "FMV relief screen"); any other FMV stays on the flat screen, and F8 > Movies says why.

Recommended relief settings (F8 > Movies > 3D movies; these are the defaults since 6 Nov 2026, from the owner's own
tuning on converter v2 files): `amount` 1.00, `Depth behind the screen` 10 m (ini `fmv_depth_range=10`), `pop-out in front`
0.5 m (`fmv_depth_pop=0.5`), Depth grid `640, smooth (recommended)` (`fmv_depth_grid=1`), `Edge softening` 1.0 depth texels
(`fmv_depth_soften=1.0`); `shimmer smoothing` 0.36 worked well for him (the default stays 0.6). A larger screen distance (he used
5.2 m) gives the depth more room: the comfort limits allow more pop-out the further the screen is. The sliders go to 20 m
and 2 m, but at a near screen the limits cap them (+1 deg in front, -1.5 deg behind) and the line next to the sliders says
"limited". An ini saved by an older build keeps its own range and pop-out; set them by hand to try these. The
`320` grid choice shows sharp v2 edges as a staircase; the third choice, `640, guided` (round 10, shown in developer mode
only), is experimental and streaks at silhouettes.

**The depth is derived from Square Enix's videos: it is made locally, it stays private, and it is never shipped.**
The folder holds `PRIVATE-do-not-share.txt`; `package-release.ps1` fails on any `.fvd` or `fmvdepth\` path;
`install-mod.ps1` never deletes it (not even `-Uninstall -Purge`, which says where it is); `build-mod.ps1` and
`run-ffx.ps1` leave it alone; `.gitignore` covers `*.fvd`, the previews and every folder named `fmvdepth` (except
`tools/fmvdepth/`, the converter's source); the converter refuses to write inside a git checkout or the game's `data\`
folder (junctions resolved). From 0.2.0-alpha.1 the converter is in the player zip (`tools\convert-fmv-depth.ps1` and
`tools\fmvdepth\`'s .py files, by name; never its tests, never any depth), with **`Make 3D movies.cmd`** at the zip's root:
it lists what it needs, asks for a quick preview (`-Preview`) or the whole list, runs the converter and says what to tick
next. Its README (section 6, "3D movies") is the players' version of this section. `Check setup.cmd` reports how many
`.fvd` files there are, where, and whether `manifest.json` is there (INFO only), and the packs of your own in `hands\`
(the state folder's, and any still in the mod folder).

Requirements:

| | |
| --- | --- |
| NVIDIA GPU | 8 GB VRAM or more, a current driver (528+ for CUDA 12.4). Designed on an RTX 3080 Ti (12 GB). |
| Python | 3.10 - 3.13 (`winget install Python.Python.3.12`); the script makes its own venv |
| ffmpeg + ffprobe | any recent build on PATH (`winget install Gyan.FFmpeg`), or `-Ffmpeg <path>` |
| Disk | ~1.2-1.5 GB of `.fvd` for the US list (estimate from a proxy; measure on the first run), plus ~3-5 GB for `%LOCALAPPDATA%\ffxvr\fmvdepth-venv` (PyTorch with CUDA) and ~110 MB of weights |
| Time | US list (61 videos, 86,353 frames, 48 min of video) on a 3080 Ti + i9-12900KF: converter 0.1 took 22 min. 0.2 (per-shot windows, sharper edges on the CPU while the GPU runs the next window) is estimated at ~35-45 min with the defaults (up to ~1 h if FFX's depth turns out very edge-dense), ~1.1-1.2 h with `-Flip`, ~1.3-1.6 h with `-InputSize 714`, ~2.3-2.9 h with both (an overnight job; estimates until measured, assuming ~1,000 shots in the list). Ctrl+C stops within a second or so; finished videos are kept. `-InputSize 392` is faster. |
| Disk | while converting, a few GB free in the output folder for one very long shot (its depth is held in a temporary `fvdshot-*` file past 2,400 frames, deleted afterwards; a leftover from a power cut is deleted on the next run) |

First run sets up, under `%LOCALAPPDATA%\ffxvr\`: `fmvdepth-venv\` (pinned torch 2.6.0 + torchvision 0.21.0 from the
PyTorch cu124 index, numpy, OpenCV headless, einops, easydict, tqdm), `fmvdepth-vda\` (the model code at commit
4f5ae23, from GitHub; its files are checked against their SHA-256) and `fmvdepth-models\` (the Small weights, from
Hugging Face revision 2568753 (`$WeightsRev`), checked against the SHA-256 pinned in the script, `$WeightsSha256`: a
download or a file on disk with another hash is refused; with the pin empty the script prints the hash it got and
refuses). Delete those folders to remove them.

    # S0, the quality check: SIN_us and BTS_us, then video | depth previews in fmvdepth\preview\ (private)
    powershell -ExecutionPolicy Bypass -File .\tools\convert-fmv-depth.ps1 -Preview
    # everything the US game plays (resumes: finished videos are skipped)
    powershell -ExecutionPolicy Bypass -File .\tools\convert-fmv-depth.ps1

Options: `-Only A,B`, `-All` (all 95 files), `-Region us|jp|asia`, `-InputSize 518|714|392` (default 518, what the
model was trained at; 714 for finer detail at about twice the model time and VRAM), `-Flip` (each window also run
mirrored and averaged: less noise, no left/right bias, twice the model time), `-Force`, `-Frame N` (a PNG of one frame
with `-Preview`), `-Gray`, `-List`, `-SetupOnly`, `-OutDir`. Out of GPU memory: it says so; run again with
`-InputSize 518` (from 714) or `392`.

**Converter 0.2 (5 Nov 2026)** makes better depth from the same model: the model's windows restart at every cut, a
flash is no longer a cut, each shot gets one fixed depth range (nothing sinks back when something enters, no flat
plateau on the nearest 2 %; dissolves and fades through black are handled), a centred temporal filter removes most of
the flicker without lag, and silhouettes are sharpened at the model's resolution before the shrink (design-notes,
"Converter 0.2"). The file format stays version 1; 0.2 files carry a header flag (HF_SEGMENT_RANGE) that tells the
mod not to re-normalise them per shot: play them with a mod build from fmv-relief 9812b55 or later (an older build
shows short shots and dissolves with the wrong depth range). Each video records the settings it was made with: the
first run of 0.2 converts every video again by itself (the log says how many and why), and any later change of
`-InputSize` or `-Flip` does the same, while videos already made with the same settings are skipped. Overnight, the
most thorough settings (714 has not been compared with 518 on the real videos yet: the A/B below is that check):

    powershell -ExecutionPolicy Bypass -File .\tools\convert-fmv-depth.ps1 -InputSize 714 -Flip

To compare first without touching the main folder: `-Only SIN_us,BTS_us -Preview -OutDir <another folder>` with and
without those options. Tests (no torch, no GPU, no game data): `python -m unittest discover -s tools/fmvdepth/tests`
(the end-to-end test needs ffmpeg on PATH).

Depth quality figures (read-only, prints numbers; noise, pumping, the model's window stride, clipping, per-shot raw range):
`& "$env:LOCALAPPDATA\ffxvr\fmvdepth-venv\Scripts\python.exe" tools\fmvdepth\fvd_stats.py <game>\fahrenheit\state\global\ffxvr\fmvdepth\opn_us.fvd
<...>\sin_us.fvd <...>\end_us.fvd --shots` (the converter's venv: XPRESS needs Windows' cabinet.dll). Send the output.

## Settings reference

Every player-facing key in the settings (`<game>\fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule`; `ffxvr.ini` before
0.2.0-alpha.1), with the default a fresh install has and the
control that sets it in F8 (the tab and section in bold; the same key is at the end of each control's tooltip). The ranges
are the ones the file accepts. Keys that only the Developer tab draws (the `diag_*` switches, the old bone hands'
`hands_*`, `fp_head_reach`, `fp_head_parts`, the `shadow_*` tuning, `sphere_carry_offset`, `hd_cluster_cache` (default 1 since
0.1.0-alpha.1: the field and battle maps' textures stay loaded across random battles in one zone), `load_lock_release`,
`slow_guard` and the rest of `k_dev_keys` in `src/managed/menu.cs`) are left out: leave them alone unless asked.
Not in F8 at all: `ini_rev` (the file's revision, written by the mod), `menu_tab` (the tab last selected),
`overlay_open` (whether the F8 window was open), `turn_mode` / `turn_snap` / `turn_blink` (older turning keys; F8 only
offers smooth turning), `hide_list`, `markers_game_art`, `hands_cal`, `hands_px_left`, `hands_dev` (developer leftovers).
`diag_verbose` is the header's **Developer** checkbox (default 0).

**View > Starting**

| Key | Default | In F8 |
|---|---|---|
| `headset_autostart` | 0 | "Start in the headset" |
| `start_view` | 1 | 0 "seat", 1 "first person", 3 "third person", 2 "diorama" |
| `overlay_at_start` | 1 | "Open this menu at start" |

**View > View**

| Key | Default | In F8 |
|---|---|---|
| `world_scale` | 94 | "World size"; 10..300 units per metre |
| `head_position` | 1 | "Lean with your head" |
| `seat` | 1 | "Seat view: look around freely" |
| `headset_fov` | 1 | "Use the headset's full field of view" |
| `pitch_follow` | 0.85 | "Follow the camera's tilt" (0..1) |
| `seat_height` | -78 | "Seat height" (-5000..5000) |
| `seat_forward` | 0 | "Seat forward" (-5000..5000) |

**View > Third person & diorama**

| Key | Default | In F8 |
|---|---|---|
| `tp_distance` | 24 | "distance" (4..120) |
| `tp_height` | 22 | "height" (0..60) |
| `tp_pitch` | -8 | "pitch" (-60..30) |
| `tp_follow_rate` | 0 | "heading follows the run" (0..180) |
| `follow_distance` | 60 | "follow distance" (10..300) |
| `follow_height` | 25 | "follow height" (0..150) |
| `diorama_floor` | 8 | "Diorama floor" (0..40) |
| `anchor_smooth_ms` | 0 | "Follow smoothing (ms)" (0..500) |

**View > First person**

| Key | Default | In F8 |
|---|---|---|
| `fp_body_mode` | 0 | 0 "hide all", 1 "show body, hide head", 2 "show everything" |
| `fp_battle_hide` | 1 | 1 "hide by model (only your own character)", 0 "hide by distance (the old rule)" |
| `fp_head_anchor` | 1 | 0 "fixed", 1 "follow the head (swim, crouch)", 2 "full head bone" |
| `fp_eye_height` | 18 | "Eye height (units)" (0..40), with "fixed" |
| `fp_head_up` | 1.5 | "Eye offset from the head (units)" (-5..10; negative lowers the eye below the head bone), with "follow the head" or "full head bone" |
| `fp_head_fwd` | 1.5 | "forward (units)" (0..6), with "full head bone" |
| `fp_head_smooth` | 1 | "Head smoothing" (0.05..1; 1 = none), with "follow the head" or "full head bone" (the default was 0.35 until December 2026; a settings file keeps the value it has) |
| `fp_self_shadow` | 1 | "Your own shadow" |
| `fp_event_hold` | 1 | "Steady view during scripted moves" |
| `fp_event_leash` | 12 | "slack (units)" (5..40) |
| `ride_smooth` | 1 | 0 "off", 1 "height", 2 "height + sideways" |
| `ride_smooth_ms` | 150 | "ms" (0..1000) |
| `ride_hide_mount` | 0 | "Riding: also hide the chocobo" |
| `ride_hide_radius` | 6 | "radius" (0.5..12) |

**View > Comfort**

| Key | Default | In F8 |
|---|---|---|
| `cut_recentre` | 1 | "face the new view" |
| `cut_blink` | 0 | "blink" |
| `follow_pans` | 0 | "Follow camera pans" |
| `follow_rate` | 20 | "speed (deg/s)" (1..360) |
| `eye_jump_blink` | 6 | "frames" (0..15) |
| `eye_jump_units` | 8 | "distance (units)" (4..40) |

**View > Panels**

| Key | Default | In F8 |
|---|---|---|
| `ui_panel` | 1 | "Game menus and subtitles on a floating panel" |
| `ui_distance` | 1.5 | "Panel distance (m)" (0.5..4) |
| `ui_width` | 1.6 | "size (m)" (0.5..4) |
| `ui_height` | 0 | "Panel height (m)" (-0.5..0.5; + raises the panel's centre, kept as an angle when the panel comes closer) |
| `ui_tilt` | 0 | "tilt (deg)" (-30..30; + tips its top toward you) |
| `ui_adaptive` | 1 | "Bring the panel in front of nearby objects" |
| `ui_backing` | 0.35 | "Darken behind the panel" (0..1) |
| `dream_overlay` | 1 | 1 "hide", 2 "tint both eyes", 0 "on the panel (old)" |
| `backdrop_mode` | 1 | 1 "on the big screen", 0 "3D props over the painting" |
| `imgui_layer` | 1 | "Show mod menus in the headset (this menu, Fahrenheit's menus)" |
| `fh_menu_on_screen` | 1 | "Save screen on the big screen" |
| `overlay_text_scale` | 1.00 | "Menu text size"; 0.5..2 in steps of 0.05 |

**View > Graphics & performance**

| Key | Default | In F8 |
|---|---|---|
| `shadow_cam` | 1 | "Character shadows" |
| `cull_dist` | 1 | "Never hide distant characters (no pop-in)" |
| `cull_scene` | 1 | "Draw the whole scene (fixes edge pop-in; costs GPU)" |
| `msaa` | 4 | 0 "game (8x)", 4 "4x", 2 "2x" |
| `hist_mode` | 1 | 1 "off", 0 "game", 2 "skip pass" |
| `heat_haze` | 0 | 0 "off in the headset", 2 "as the game", 1 "per eye" |

**Controls > Controllers**

| Key | Default | In F8 |
|---|---|---|
| `vrpad` | 1 | "Use the VR controllers as the gamepad" |
| `haptics` | 1 | "Controller rumble" |
| `haptics_gain` | 0.8 | "strength" (0..1) |
| `grip_lbrb` | 1 | 0 "off", 1 "in battle, seat and diorama", 2 "everywhere" |
| `grip_tap_ms` | 300 | "squeeze length (ms)" (150..500) |
| `grip_tap_press_ms` | 0 | 0..150; ini only |
| `vd_overlay_mask` | 1 | "Keep Virtual Desktop's chord (both stick clicks) away from the game" |
| `imgui_vrpad` | 1 | 0 off, 1 "Controllers in Fahrenheit's save screen", 2 also "and in every mod menu (Start and Back too)" |
| `imgui_vrpad_strict` | 0 | ini only |

**Controls > Turning**

| Key | Default | In F8 |
|---|---|---|
| `turn_stick` | 1 | "Turn with the right stick" |
| `turn_rate` | 90 | "speed" (10..360) |
| `stick_reproject` | 1 | "Extra-smooth stick turning (headset rate)": 0 off, 1 "first person + seat", 2 "all views (approximate)" |

**Controls > Moving**

| Key | Default | In F8 |
|---|---|---|
| `move_remap` | 1 | "Walk where you look (first person)" |
| `move_invert` | 0 | "invert" |
| `move_remap_walk_only` | 1 | "... only while walking" |

**Controls > Grab the world**

| Key | Default | In F8 |
|---|---|---|
| `gestures` | 1 | "Grab the world with the grips (seat and diorama)" |
| `gest_tilt` | 1 | "wrist-roll tilt" (-2..2) |
| `gest_pan_gain` | 1 | "pan speed" (1..6): the grab's pan per metre pulled, seat and diorama (third person stays 1:1) |
| `gest_pan_accel` | 0 | "faster when pulled quickly" (0..2): more pan for a quick pull, from 0.25 m/s, full at 1 m/s |

**Controls > Menu panel (in the headset)**

| Key | Default | In F8 |
|---|---|---|
| `vr_menu_panel` | 1 | "This menu on its own panel in the room" |
| `vr_menu_chord` | 1 | "Left grip + left menu button opens or closes this menu" |
| `vr_menu_distance` | 1.0 | "distance (m)" (0.4..2.5) |
| `vr_menu_height` | -0.15 | "height (m)" (-0.6..0.3) |
| `vr_menu_scale` | 1.0 | "size" (0.6..2) |
| `vr_menu_hand` | 0 | 0 "either hand", 1 "right", 2 "left" |
| `vr_menu_haptics` | 1 | "ticks" |

**Battle > Battle view**

| Key | Default | In F8 |
|---|---|---|
| `battle_view` | -1 | -1 "as now", 1 "first person", 3 "third person", 2 "diorama" |
| `battle_anchor` | 1 | "Battle diorama: centre on the fight" |
| `battle_view_reset` | 1 | "Battle diorama: start each battle from the default view" |
| `battle_follow` | 1 | "First person in battle: ride along with the active character" |
| `bt_tag` | 1 | 0 "wait for him", 1 "tag on the spot", 2 "ride in with him" |
| `bt_tag_dist` | 6 | 1..20 units |
| `battle_anchor_smooth_ms` | 0 | "Battle follow smoothing (ms)" (0..3000) |
| `battle_face` | 1 | 0 "off", 1 "body forward", 2 "where you look" |

**Battle > Characters and effects**

| Key | Default | In F8 |
|---|---|---|
| `battle_cam_hide` | 0 | 0 "keep them shown", 1 "hide them, as the game does" |
| `late_3d_layer` | 1 | 1 "in 3D", 0 "on the menu panel, as before" |
| `fx_face_eyes` | 0 | "Aim spell effects at your eyes" |

**Battle > Weapons**

| Key | Default | In F8 |
|---|---|---|
| `weapon_hands` | 1 | "Weapon in your hand (first person)" |
| `weapon_hands_armour` | 1 | "armour model in the left hand" |
| `weapon_hands_od` | 1 | "also in Swordplay and Bushido" |
| `weapon_hands_od_sword` | 1 | F8 > Developer > Weapons, "Swordplay and Bushido hits are measured on the real sword": the sword keeps its grip in those windows either way; 1: the swing and the strikes are measured on it as drawn, from the weapon's root along its blade out to its tip (the grip's blade value); 0: Tidus's swing is measured at the hand and Auron's targets are cut by the old glowing blade's line, not drawn under the sword but for its faint trail (Practice targets keep the glowing blade). It replaces `weapon_hands_od_tip`, which is now ignored |
| `weapon_grip_<name>` | per character | F8 > Developer > Weapons: x, y, z (cm), a, b, c (degrees), blade (cm); `<name>` is tidus, yuna, auron, kimahri, wakka, lulu or rikku |
| `armour_grip_<name>` | 0, -7.5, 13, 0, 0, 0 | F8 > Developer > Weapons: x, y, z (cm), a, b, c (degrees) |

**Battle > Battle start**

| Key | Default | In F8 |
|---|---|---|
| `battle_transition` | 1 | 2 "frozen world", 1 "head-locked", 0 "original" |

**Battle > Target cursor**

| Key | Default | In F8 |
|---|---|---|
| `cursor_look` | game | "Use the game's cursor art"; `game` / `mod` |
| `cursor_hand_size` | 1 | "Hand size" (0.3..3) |
| `marker_scale` | 1 | "Cursor size" (0.2..5) |
| `marker_lift` | 2 | "lift" (-5..20) |
| `fp_self_marker` | 0 | 0 "low", 1 "hidden", 2 "normal" |

**Battle > Blitzball**

| Key | Default | In F8 |
|---|---|---|
| `blitz_overlay` | 1 | "Scoreboard and radar on the panel" |

**Battle > 3D damage numbers (experimental)**

| Key | Default | In F8 |
|---|---|---|
| `dmg3d_show` | 0 | "3D damage numbers" |
| `dmg3d_scale` | 1 | "size" (0.3..3) |
| `dmg3d_lift` | 0 | "lift" (-10..20) |
| `dmg3d_hide2d` | 0 | "hide the flat numbers" |

**Overdrives > Gestures**

| Key | Default | In F8 |
|---|---|---|
| `od_gestures` | 1 | "Overdrive gestures (the buttons keep working)" |
| `od_gest_lulu` | 1 | "Lulu: circles for Fury" |
| `od_circle_cm` | 4 | "smallest circle (cm)" (1..20) |
| `od_lulu_stick` | 0 | 0 right, 1 left, 2 both: "stick for Fury" |
| `od_gest_tidus_swing` | 0 | "Tidus: swing for Swordplay" |
| `od_slash_speed` | 1.6 | "swing speed (m/s)" (0.8..5) |
| `od_gest_auron` | 2 | 0 "off", 2 "strike the targets", 1 "slashes and punches" |
| `od_gest_haptics` | 1 | "Buzz on hits and misses" |
| `od_visuals` | 1 | "Guides near your hands" |
| `od_visual_size` | 1 | "size" (0.5..2) |
| `od_bar_art` | 1 | "Overdrive bar art (local pack)": Tidus's Swordplay bar from the art pack in `art\odbar` and a countdown bar above Lulu's ring; without the pack, or 0, the plain bars (Lulu's countdown plain too). Fury's hit count ("x5", the game's own counter: the spells Fury will cast) sits at the countdown's right end either way |
| `od_bar_plate` | 0 | "ornate base plate" (with the bar art) |
| `od_bar_hide2d` | 1 | "Hide the game's Swordplay bar": the game's bar in Tidus's states 1-10 (the intro to the result), and the limit window's plates from the end of the intro until our bar has faded, while our bar can show: a battle in the headset's 3D view, "Tidus: swing for Swordplay" and the guides on, and (above the hand) the right controller tracked. It is patched at launch, so turning it on waits for the next launch. |
| `od_fury_hide2d` | 1 | "Hide the game's Fury window": the game's Fury window (its hit count, gauge and caption) in Lulu's states 1-10, and the limit window's plates from the end of the intro until our countdown has faded, while our countdown and hit count can show: a battle in the headset's 3D view, "Lulu: circles for Fury" and the guides on, and (above the hand) a controller tracked. It is patched at launch, so turning it on waits for the next launch. |
| `od_hide2d_scenes` | 1 | "and the window's frame scene": with the game's Swordplay bar, Fury window (or Auron's Bushido row) hidden, its held frame scene is left out too, once its intro has played. Only that scene; the battle's own windows stay. |
| `od_bar_place` | 0 | "Swordplay / Fury bar": "in front of you" (0) or "above your hand (as before)" (1). It moves Tidus's bar and Lulu's countdown; Lulu's ring stays at your hand. |
| `od_bar_dist` | 0.6 | "distance (m)" of the bar in front of your eyes (0.35..1.2) |
| `od_bar_height` | 0 | "height (m)" of the bar in front, up (+) or down (-) from eye level (-0.4..0.4) |
| `od_bar_layer` | 1 | F8 > Developer > Inspect, "Overdrive bar in front on its own layer": the bar in front is drawn over the game's UI panel. 0 draws it into the 3D image, where the panel can cover it. |
| `od_bar_force_hide` | 0 | F8 > Developer > Inspect, "Force-hide the game's Swordplay bar, Bushido row and Fury window in states 3-4 (test)": skips the game's bar, plates, Bushido row, Fury window and their frame scenes in those states, whatever the hide decides (needs `od_bar_hide2d`, `od_targets_hide2d` or `od_fury_hide2d` at launch) |

**Overdrives > Bushido targets**

| Key | Default | In F8 |
|---|---|---|
| `od_targets_blade_pitch` | 0 | "Blade angle (deg)" (-45..45) |
| `od_targets_dist2` | 0.76 | "distance (m)" (0.35..0.9) |
| `od_targets_height2` | -0.30 | "height (m)" (-0.5..0) |
| `od_targets_size` | 1.6 | "size" (0.6..1.6) |
| `od_targets_spread` | 0.36 | "spacing (m)" (0.25..0.6) |
| `od_targets_time` | 2 | "More time for Bushido (x)" (1..3) |
| `od_targets_art` | 1 | "Target art (local pack)" |
| `od_targets_badge` | 0 | "Show the button letter" |
| `od_targets_hide2d` | 1 | "Hide the game's Bushido row" |
| `od_bushido_live` | 1 | "Keep the view live in Bushido": while Bushido's inputs are up the game shows a dimmed still picture of the battle; 1 shows the live view there instead (dimmed the same, both eyes), so the sword in your hand and the world keep moving. In a battle in the headset's 3D view with the overdrive gestures and Auron's on. 0: the game's still. |

**Movies > 3D movies (experimental; needs the depth pack, a developer tool for now)**

| Key | Default | In F8 |
|---|---|---|
| `fmv_depth` | 0 | "Movies in 3D (needs the depth pack)" |
| `fmv_depth_amount` | 1 | "amount" (0..1) |
| `fmv_depth_range` | 10 | "Depth behind the screen" (0.5..20) |
| `fmv_depth_pop` | 0.5 | "pop-out in front" (0..2) |
| `fmv_depth_grid` | 1 | 1 "640, smooth (recommended)", 0 "320", 2 "640, guided" |
| `fmv_depth_soften` | 1 | "Edge softening (depth texels)" (0..1.5) |
| `fmv_depth_smooth` | 0.6 | "shimmer smoothing" (0..0.95) |
| `fmv_depth_flat_subs` | 0 | "Keep subtitles flat" |

**Movies > Big screen**

| Key | Default | In F8 |
|---|---|---|
| `screen_mode` | 0 | 0 "auto", 1 "always", 2 "never" |
| `screen_width` | 2.5 | "Screen size (m)" (1..16; also both grips on the 3D cinema screen) |
| `screen_distance` | 2.5 | "distance (m)" (1..12; also a grip and its stick on the 3D cinema screen) |

**Movies > 3D cinema screen**

| Key | Default | In F8 |
|---|---|---|
| `stereo_screen_blitz` | 1 | "in blitzball" |
| `stereo_screen_all` | 0 | "everywhere" |
| `stereo_screen_depth` | 1 | "Depth" (0..6; also F8 > View > View, "depth", next to "3D cinema screen") |
| `stereo_screen_auto` | 1 | "Auto depth" |
| `stereo_screen_max_pop` | 2.5 | "max pop-out (% of the screen)" (0..6) |
| `stereo_screen_plane` | 300 | "Screen plane" (10..5000) |
| `stereo_screen_grab` | 1 | "Grab the screen: a grip + its stick = distance, both grips = size" |
| `stereo_screen_text` | 0 | "Cinema text": 0 "on the screen, in front of the picture", 1 "on the floating panel", 2 "in the picture" (also F8 > View > View, under "3D cinema screen") |
| `stereo_screen_text_front` | 0.3 | "in front (m)" (0..2): how much nearer than the pop-out limit the text sits |

The same screen on demand, not saved (each launch starts in your start view): **right grip + left stick click**, the
**Delete** key, or F8 > View > View > "3D cinema screen" switch it on and off from any view. The view switch (End, right
grip + right stick click) also leaves it for the view you were in, and picking a view in F8 leaves it for that view.
Menus, movies and painted rooms keep their own screens; in battle it shows the battle camera; in blitzball
(`stereo_screen_blitz`) and with "everywhere" the screen is on anyway.

While it is up (not in blitzball, where the grips and sticks play the game, nor while a field menu, the sphere grid or
a save screen is up: their LB / RB), a grip squeezed holds it, with a short
buzz: that hand's stick up / down moves it farther / nearer (1 m/s at full push), and with both grips held, moving the
hands apart / together makes it bigger / smaller. Letting go keeps it: the size and distance are saved as
`screen_width` / `screen_distance`. Home re-places it in front of you as before. While a grip holds it the game gets
nothing from the controllers and the view does not turn; the stick that moved it stays away from the game until it is
centred, and a squeeze that moved it is no LB / RB (a quick squeeze still is, at its release; in battle as always). A
grip already held when the screen comes up is not taken. The seat / diorama world grab is off while the screen is up.
With VR hands on and "the 3D cinema screen" ticked in F8 > Hands (on by default) your hands are drawn in the room in
front of it, at the controllers (not in battle or a field menu).

Text: the game's subtitles, text boxes, menus and battle window ("Cinema text", F8 > View under the toggle, or here). By
default they are a layer of their own over the screen, lined up with the picture as in the flat game but set in front of
it: each eye sees the text a few millimetres aside (crossed), so your eyes meet it a little nearer than the nearest the
picture may come (the "max pop-out" limit), `stereo_screen_text_front` metres nearer still. Nothing the auto depth holds
(the characters) comes in front of it; near scenery is not held by the auto depth and can (and with "Auto depth" off
nothing is held). F8 shows where the text is now (on an 8 m screen at 5.2 m with 0.1 % pop-out and the default 0.3 m:
about 4.3 m). "on the floating panel" puts it on the 3D view's panel instead (View > Panels: distance, size, height,
tilt; it needs "Game menus and subtitles on a floating panel" on), and "in the picture" is the old way (the same in both
eyes, on the screen's surface). Blitzball's scoreboard and radar ("Scoreboard and radar on the panel") go with the text.
The VR hands are drawn over the text. Cost: one more full-size copy, a clear and the text's copy per frame with text
(about 0.1-0.3 ms on an RTX 3080 Ti), only while the 3D cinema screen is up.

Depth: the far background never lies wider apart on the screen than your eyes (with "Auto depth" off too, since the cinema
grab), so on a big screen that limit, not the slider, sets the depth (with the game's usual camera about 0.6 on a 2.5 m
screen, 0.2 on an 8 m one; F8 shows what the screen really uses next to the slider). Above 3 the slider lets the far background come up to nearly
parallel eyes (about a fifth more depth at 6), never past them. A smaller screen, or more pop-out, gives rounder 3D.

**Hands**

| Key | Default | In F8 |
|---|---|---|
| `vr_hands` | 1 | "VR hands: your own hands at the controllers" |
| `vr_hands_pack` | generic-glove | "hand model:"; a folder under the mod folder's `hands\` (`generic-glove` the dark glove, `generic` the bare hand) or, for your own, under `<fahrenheit>\state\global\ffxvr\hands\` |
| `vr_hands_views` | 17 | the "show in" checkboxes, as bits added up: 1 first person (always), 2 "the diorama", 4 "third person", 8 "the seat view", 16 "the 3D cinema screen" (in the room in front of it; added once to settings older than `ini_rev` 3) |
| `vr_hands_rest_curl` | 0.20 | "idle finger curl" (0..1) |
| `vr_hands_scale` | 1.00 | "size" (0.8..1.25) |
| `vr_hands_cal` | empty | set by **calibrate: 10 s countdown**; empty = the default placement |
| `vr_hands_tap` | 1 | "tap to press action (squeeze the grip and push your hand forward)" |
| `vr_hands_tap_sens` | 1.00 | "tap sensitivity" (0.5..2) |
| `vr_hands_tap_dialogue` | 0 | "also advance dialogue (tap while a text box is up)" |
| `vr_hands_tap_haptic` | 1 | "haptic tick" |
| `vr_hands_tap_point` | 0 | "require a pointing finger (index off the trigger)" |
| `vr_hands_tap_hold_grip` | 0 | "don't pass the grip to the game while a tap can fire (LB / RB)" |
| `vr_hands_tap_button` | a | `a` / `b` / `x` / `y`; ini only |
| `vr_hands_tap_press_ms` | 100 | 60..300; ini only |
| `sphere_hands` | 1 | "Grab spheres with your hands (Cloisters of Trials)" |
| `sphere_carry` | 1 | "Carried sphere in your hand" |
| `sphere_fast` | 1 | "Fast sphere grab" |
| `sphere_fast_factor` | 6 | "speed" (1..12) |
| `sphere_carry_seq` | 1 | "Sphere straight to and from your hand" |
| `vr_hands_yaw` | 0 | "yaw" (-45..45) |
| `vr_hands_pitch` | 0 | "pitch" (-45..45) |
| `vr_hands_roll` | 0 | "roll" (-45..45) |
| `vr_hands_off_right` | 0 | "out" (-0.10..0.10) |
| `vr_hands_off_up` | 0 | "up" (-0.10..0.10) |
| `vr_hands_off_back` | 0 | "back" (-0.10..0.10) |
