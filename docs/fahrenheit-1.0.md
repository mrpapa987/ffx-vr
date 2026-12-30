# Moving to Fahrenheit 1.0 (and .NET 11): checklist

Written 13 Dec 2026, against Fahrenheit 1.0.0-alpha12 (the release FFX VR 0.1.0-alpha.2 is tested with). Tick these off
when Fahrenheit's next release comes out. Upstream docs (paths in
[fahrenheit-crew/fahrenheit](https://github.com/fahrenheit-crew/fahrenheit)): `docs/guides/guide-install.md`,
`docs/guides/guide-compat.md`, `docs/guides/guide-error-reporting.md`, `docs/design/settings.md`, `docs/design/install-structure.md`.
Re-read them at the release: what is below is what they said on 12 Dec 2026.

**20 Dec 2026: Phase 3 (the owner's tests in the headset) has begun: what is verified and what is not is at the top of
"Phase 3" below.**

**18 Dec 2026: Fahrenheit 1.0.0 is out (tag `v1.0.0`, commit 4892fc6). Branch `fh-1.0` does the move in phases. Phase 1
(the build) and Phase 2 (install, launch, prerequisites, crash logs, the docs; 19 Dec 2026) are ticked below;
`python3 tests/pins.py` checks both. What is left: the owner's tests ("Phase 3: verify after the move"), the list in "Deferred"
and the questions in "Questions for upstream". The decisions and their reasons: `docs/design-notes.md`, "Fahrenheit
1.0.0: install, launch, prerequisites, crash logs"; what the tools expect: `docs/setup.md`.**

**Decided: no more releases for the alphas.** 0.2.x needs Fahrenheit 1.0.x. 0.1.0-alpha.2 is the last release for
1.0.0-alpha12.

## Fahrenheit 1.1.0 (FFX VR 0.3.0-alpha.1)

Fahrenheit 1.1.0 (tag `v1.1.0`, commit c649d29, 22 Dec 2026: 15 commits after 1.0.0) is the recommended release from
FFX VR 0.3.0-alpha.1 on; 1.0.x still works. Decided by the owner on 30 Dec 2026 after a week of play on 1.1.0 with no
Fahrenheit problem. The assessment is kept outside the repository; the facts it rests on:

- [x] **Built against 1.0.0, runs on both.** `ffxvr.csproj` stays `Fahrenheit.Sdk/1.0.0` (`$FfxvrFhSdkVersion`). Nothing
      FFX VR calls was removed, renamed or re-signed in 1.1.0 (its only binary break, `FhModContext.Modules` becoming an
      `IReadOnlyList`, is not used by us). The manifest has no Fahrenheit-version field and the assembly is not
      strong-named, so the 1.0.0 reference binds to the loaded 1.1.0 `fh`. A build against 1.1.0 would not load into
      1.0.x, so the SDK moves only when a 1.1-only API is needed (the F7 page below).
- [x] **The tools** (`tools/paths.ps1`): `$FfxvrFhVersion` 1.1.0 / `$FfxvrFhCommit` c649d29 (the zip and page the docs
      name, `fahrenheit_release_windows_v1.1.0.zip`), `$FfxvrFhTested` (v1.0.0 and v1.1.0), `Get-FfxvrFhVerdict` (1.0.x
      and 1.1.x pass, 1.2 and later untested). On a 1.0.x, `Install.cmd` and `Check setup.cmd` say 1.1.0 is recommended,
      with the update steps. `tests/pins.py` and `tools/selftest-paths.ps1` run the case table.
- [x] **.NET and Visual C++.** 1.1.0 still builds for `net11.0` and its `guide-install.md` asks the same (.NET 11 and the
      Visual C++ Redistributable, x86 and x64). Its mod manager's Visual C++ check went down to 19.52.**37025** (#462);
      our `$FfxvrVcMin` stays 14.52.37029, which satisfies both releases.
- [x] **#457, `_NO_DEBUG_HEAP=1`.** Stage 0 now starts the game without the Windows debug heap (the "Deferred" item
      below is done upstream).
- [x] **#444, the path normalisation hooks are gone** (`ClusterManager::loadPCluster`, `getPClusterByName`,
      `fiosUnifyFilename`). The HD cluster cache (`hd_cache.cs`) and our `loadPCluster` detour now see the game's own raw
      paths and its own normaliser. Verified on the owner's PC on 1.1.0: the `HDC:` lines classify the paths correctly.
      The comments in `hd_cache.cs`, `load_diag.cs` and `hook_guard.cs` still describe 1.0.0's chaining (no logic change
      needed; a comment pass can follow).
- [x] **#467, F7 pauses the game** (the main loop is skipped while the F7 screen is open; FMV, voice and SFX are paused
      and resumed). The player docs say so. F7 in the headset stays untested.
- [x] **#462, the mod manager** truncates `mods\loadorder` when it writes it (no stray tail lines, the kind our setup check
      FAILs) and keeps its `imgui.ini` in `state\global\fhmodmgr.ini` (not our folder).
- [x] **#468, crash-file names** start with the year (`yyyyMMdd_HHmmss`); our tools take crash logs by time, not name.
- [x] **New runtime hook `LocalizationManager::Initialize` (FFX.exe+0x2DB090, #466)**: not one of our patch places or hook
      targets (`docs/native-patches.md`).
- [x] **The release page** also has a Linux zip: the docs name the Windows one.
- Not used by us: `FhLangId` renames, `FhShiftJisTables` -> `FhLanguage`, the generic `FhSettingEnumChoice<T>` /
  `FhSettingDynamicChoice<T>` (#456: the old ones are gone), `FhRegistry<T>` (#471), the FMOD structs (#470), the
  `FhGui.FONT_*` properties (#472), `.rdata` fixes for Last Mission (#474), GOG v1 listed as supported (#459, docs).

## The build

- [x] `src/managed/ffxvr.csproj`: `Sdk="Fahrenheit.Sdk/1.0.0"`, version 0.2.0-alpha.1 (Phase 1).
- [x] `tools/paths.ps1`: `$FfxvrFhVersion = '1.0.0'` and `$FfxvrFhCommit` (4892fc6..., tag v1.0.0); `tools/build-mod.ps1`
      checks the csproj against `$FfxvrFhVersion`, and `package-release.ps1` too (Phase 1).
- [x] The .NET 11 SDK on the build PC: `build-mod.ps1` stops without one (`winget install Microsoft.DotNet.SDK.11`), and
      `check-prereqs.ps1` asks for 11.x (Phase 1).
- [x] `docs/setup.md`'s toolchain table: .NET SDK and runtime 11.0.x, the Visual C++ Redistributable (Phase 2; the exact
      builds on the owner's PC are not recorded there).
- [x] Fahrenheit.Sdk 1.0.0 builds for net11.0 and packs a `.nupkg` / `.snupkg` on every build (#382): build-mod and
      package-release take the managed output only from a `\net11.0\` folder (`Get-FfxvrManagedBuilds` in `paths.ps1`), and
      never deploy or ship a NuGet package (Phase 1).
- [x] `Actor.chr_name` is `byte*` in 1.0.0 (it was `char*`): our name helpers take `byte*` (Phase 1).
- [x] The zip README's `{FAHRENHEIT_RELEASE}` / `{FAHRENHEIT_COMMIT}` come from `paths.ps1`. The download file name
      changed: it is `fahrenheit_release_windows_v1.0.0.zip` (`$FfxvrFhZip`; README-zip section 2 says
      `fahrenheit_release_windows_{FAHRENHEIT_RELEASE}.zip`; `tests/pins.py` checks every doc that names it) (Phase 2).

## The runtime requirements (guide-install)

Upstream: **.NET 11 in both x86 and x64**, and the **Visual C++ Redistributable in both x86 and x64**.

- [x] `packaging/install-mod.ps1`: the detection (`Get-FfxvrPrereqs` in `paths.ps1`: `Get-FfxvrDotnet` for the 11.x
      runtime in x86 and x64, `Get-FfxvrVcRedist` for the Visual C++ Redistributable in x86 and x64, lowest version
      `$FfxvrVcMin` = 14.52.37029, read from the registry values Fahrenheit's mod manager reads) and the Install.cmd
      offer: one prompt that lists everything missing ("Install them now? [y/N]", `-InstallPrereqs`, with
      `-InstallDotNet` kept as its alias), one winget line each: `Microsoft.DotNet.Runtime.11` with `--architecture x86`
      and `--architecture x64`, `Microsoft.VCRedist.2015+.x86` and `Microsoft.VCRedist.2015+.x64`. A missing x86 one
      stops the install; a missing x64 one is a warning (Phase 2). **Not checked against winget itself** (no network
      where this was written): the owner checks the four ids with `winget show` before the release, and that winget's
      Visual C++ package is 14.52.37029 or later.
- [x] `tools/check-setup.ps1`: the same checks (read-only): x86 a FAIL with its fix ("Install.cmd can install it for
      you"), x64 a WARN (Phase 2).
- [x] The version policy (`paths.ps1` `Get-FfxvrFhVerdict`, used by `Get-FfxvrFhInfo`, install-mod and check-setup): any
      1.0.x passes, with or without a commit in the version string (the exact tested commit is "tested"); any
      `1.0.0-alpha*` and anything below 1.0.0 is a FAIL with the update steps; 1.1 and later is a WARN. The signature is
      shown, not judged (Phase 2).
- [x] Docs: README-zip sections 1, 2, 4, 5 and 7 and the quick start, `docs/setup.md`, TESTING.md
      (`docs/tester-checklist.md`), README.md, INSTALL-ALPHA.md, `docs/release.md`, the release and bug-report templates,
      the CHANGELOG (0.1.0-alpha.3's entry merged into 0.2.0-alpha.1) (Phase 2).
- [x] Replace every ".NET 10" mention (Phase 2; `tests/pins.py` lists the files it checks and the few sentences that may
      still name the old Fahrenheit: those about updating from it, and history). The list as it was on 13 Dec 2026:
      `CHANGELOG.md` (history: leave the old entries), `INSTALL-ALPHA.md`, `README.md`, `docs/design-notes.md`
      (history), `docs/setup.md`, `docs/tester-checklist.md`, `packaging/README-zip.md`, `packaging/install-mod.ps1`,
      `tools/build-mod.ps1`, `tools/check-setup.ps1`, `tools/paths.ps1`
      (`grep -rn "NET 10\|Runtime\.10\|dotnet/10" --include=*.md --include=*.ps1 .`). The tests that pin them: scratch
      `setup_chk` (case.ps1, e2e.ps1, dotnet.ps1).

## The install location

Upstream now says: extract Fahrenheit **anywhere** and run `fhstage0.exe <path to FFX.exe>`; mods go in Fahrenheit's own
`mods` folder with its `loadorder`.

- [x] Support both that and today's `<game>\fahrenheit\`: `tools/paths.ps1` has one finder every script uses
      (`Find-FfxvrFh` / `Get-FfxvrFh`: `FFXVR_FH_DIR`, then `$FfxvrFhOverride` in `tools\paths.local.ps1`, then
      `<game>\fahrenheit`; an override without `bin\fhstage0.exe` is an error, never a silent fall back).
      `packaging/install-mod.ps1`, `tools/check-setup.ps1` (its Fahrenheit section; the "wrong place" FAILs for the
      default place), `tools/run-ffx.ps1` (the game's full path as stage 0's argument; logs from the found folder) and
      the other tools (build-mod, check-prereqs, install-fahrenheit, install-texture-pack, the save tools, set-logging,
      import-hands, convert-fmv-depth, package-release's art lookup) use it. `<game>\fahrenheit\` stays the default
      and the only place the docs describe step by step (README-zip section 2 has a short "another folder" note)
      (Phase 2). Not tested yet with an override: on the owner's list below.
- [x] The private folders keep their rules wherever the mod folder is: `fmvdepth\`, the player's own `hands\<pack>\`
      (install-mod works from the mod folder it found; run-ffx's "never collect fmvdepth" prefix follows the found
      Fahrenheit folder) (Phase 2). Since 0.2.0-alpha.2 they live in Fahrenheit's state folder (below, "The player's own
      data"); the rules are the same there.

## Fahrenheit's new launcher and mod manager

- [x] `fhmodmgr` and the Start launcher (it warns about a missing .NET). Decided: `Play.cmd` keeps `run-ffx.ps1` (it
      collects our logs and has `-Desktop`), and `install-mod.ps1` keeps writing `ffxvr` into `mods\loadorder` (1.0.0's
      zip brings no such file: the installer makes it). The manager is documented as an alternative that is not the
      tested path. It rewrites `loadorder` when Play is pressed in it, from the list it read at its start, so
      install-mod (and build-mod, install-texture-pack) refuse while `fhmodmgr.exe` runs, check-setup WARNs when it is
      open and FAILs when `ffxvr` is missing from `loadorder` (Phase 2).
- [x] **The launch path and the load order match Fahrenheit's documented manual method** (fh-patches, 0.2.0-alpha.2;
      checked against 1.0.0). `guide-install.md`, "Running": "To launch manually, run `fhstage0.exe` with the full path
      to the game binary"; `run-ffx.ps1` does exactly that from `<fahrenheit>\bin`, which is also what the manager's Play
      does (`src/modmgr/src/ui/menu.cs`: working directory `bin`, `fhstage0.exe`, `<game path>\FFX.exe`; the launcher
      `fhstart.exe` only opens the manager). `guide-quick-start.md` has a mod author create `mods\loadorder` and add the
      mod id by hand, which is what `install-mod.ps1` does (one exact line; nothing in the docs forbids an installer
      from editing it). The manager reads `loadorder` at its start and on *Mods > Refresh Installed Mods* and writes it
      again on Play from its own list (`src/modmgr/src/manager.cs`), dropping a mod it has not seen: the installer's
      refusal while it is open now also says to use Refresh before Play, and README, the zip's README and setup.md
      say the same, and that `Play.cmd` is the manager's launch plus the log collection.

## Load order and hooks

- [ ] (20 Dec: all 19 start-up hooks in, in the headset; the rest of this item not yet.) The runtime now loads after other
      mods (upstream #414): re-test our hooks (the import hook, the call-site patches,
      xipad's chain, the limiter probe) and the `loadorder` line.
- [x] #414 also means our init hooks are applied before Fahrenheit's, and Fahrenheit stops at the first one that fails, so
      one failure of ours would leave Fahrenheit's own hooks out, its D3D11 set-up and so its overlay (F7, F8) included.
      The hook guard (`src/managed/hook_guard.cs`) checks each target's first bytes before queueing it: against the
      prologue in `docs/exe-analysis.md` section 26 where there is one; otherwise it refuses only a ret (C3 / C2) and
      warns about a jump or int3 already there. About 4 s after init a timer thread (not the overlay, which may never
      come up) checks that each target starts with a jump, once more 8 s later if not, and names any that does not in the
      FFX VR log and `ffxvr_diag.log`; the F8 red line is only a second signal (Phase 1). Most targets have no exact
      prologue on record yet: the launch log's `hook guard:` line lists their first bytes, to pin them later.

- [x] **FFX VR's own code patches stay native, documented** (fh-patches, 0.2.0-alpha.2; decided by the owner after the
      research of 21 Dec 2026). 23 changes in 29 places are made by `ffxvr_native.dll` outside Fahrenheit's hook API (call
      sites, branch flips, two function entries, three import slots, five Direct3D 11 vtable slots, a developer-only
      ntdll entry): all listed, with bytes, timing and the setting that turns each off, in `docs/native-patches.md`
      (docs/developers.md, "For other mod authors", points there). None is moved to a Fahrenheit hook in this round. Why: Fahrenheit's
      hook commit stops at the first insertion that fails, so each patch moved into it would be one more way to leave
      Fahrenheit's own hooks out, while today a patch that does not fit switches off only its own feature; none of the
      29 places is one Fahrenheit 1.0.0 hooks itself (its runtime hooks function entries such as Sg_MainLoop, the PInput
      update, the file loader, Present and ResizeBuffers); several cannot be expressed as a hook on a function entry
      (mid-function rewrites, register arguments, `__fastcall`) or sit on per-draw / per-node hot paths. Revisit if
      Fahrenheit's developers ask. The one live-toggled kind was hardened instead: the cull patches are written as one
      aligned 8-byte `lock cmpxchg8b` that keeps every instruction boundary (`src/native/ffxvr_codepatch.h`,
      `tests/codepatch`).

## Changed contracts to re-check

- [x] Texture loading (#379): we use none of it (our hands and target art go through the native side).
- [x] The printf hook signatures: we hook none of them.
- [x] FhCall table changes: we call and hook none of its entries (our own delegates and addresses).
- [x] `FhEncoding.decode`: the same signature in 1.0.0 (only the battle research log calls it).
- [x] The save screen's state is internal to Fahrenheit (`FhSaves` in `src/core/save_pal.cs`; it was `FhSavePal` before
      #374): we only read its address (0x8CB994), which is unchanged in 1.0.0.
- [x] Other API we use, compared between the two tags: `Globals`, `Btl.battle_state`, `BtlWindow`'s fields, `Chr`'s fields,
      `FhUtil`, `FhCallHandle` / `FhCallLocation`, `FhModule`, `FhModContext.Paths`, `FhLoad`, the manifest flags: unchanged.
      `BtlWindowType`'s names are now upper case (`MAIN`, ...): only a developer log line shows them.
- [ ] The ffx-rust symbol map is unaffected (the same FFX.exe).

## Crash handling and logs

- [x] Noncontinuable exceptions now stop the game (#388): #388 only changes what stage 0 returns for codes outside its
      crash filter; an access violation is inside it (a dump and a crash log, then passed on, as in alpha12), so our
      guarded reads behave as before. The native comments that called such a fault "fatal even inside __try" are corrected
      (Phase 1).
- [ ] **Upstream's rule for modders** (`docs/guides/guide-error-reporting.md`, "For modders"; the handlers we install are
      developer-only since 0.2.0-alpha.1: "Fahrenheit's rules for mod authors" below; the `__try` blocks remain): "**Never** install your own
      exception handlers (SEH/VEH), or devise separate/alternate error reporting systems." FFX VR installs no vectored
      handler and no unhandled-exception filter, but `src/native/ffxvr_native.cpp` has **6** frame-based
      `__try` / `__except (EXCEPTION_EXECUTE_HANDLER)` blocks (no other file has any; the other mentions of `__try` are
      comments, including one in `ffxvr_cpu.h`):
      - `looks_like_return` (a stack scan's return-address test: it reads the code bytes before an address),
      - `fr_plain_copy` (the copy inside the exe's image),
      - `ffxvr_safe_read` (the export managed code reads game memory through),
      - `guarded_read_floats`,
      - `guarded_read_xy`,
      - `odt_count_write` (Bushido's countdown, written by an interlocked compare-exchange: a write, not a read).

      Decide, or ask upstream, whether a frame-based `__try` around a read (or that one write) counts as "your own
      exception handler". If it does, replace each with an access that checks the pages first (`VirtualQuery`, as
      `ffxvr_safe_read` already does before its copy; `module.cs` describes those reads) and never faults on purpose.
      (fh-compliance, 0.2.0-alpha.1: read literally, the guide's "SEH" covers them, so they are to go: "Deferred". The
      comment in `ffxvr_native.cpp` above `range_readable_at` says so. The other half of the rule is done: our own
      last-words handlers are developer-only and off by default, see "Fahrenheit's rules for mod authors" below.)
- [x] Stage 0's error logs and upstream's guide-error-reporting: `<fahrenheit>\crash\<time>.log` and `.dmp`, written for a
      crash and also for a first-chance access violation or C++ exception that was then handled. README-zip section 7,
      TESTING.md, README.md, INSTALL-ALPHA.md and the bug-report template say what they are, that one can appear without
      a crash, that they contain the Windows user name (look before posting; a `.dmp` only privately). `run-ffx.ps1`
      copies this run's `crash\*.log` (never a `.dmp`) into the run's log folder; `check-setup.ps1` names the newest one
      (INFO) and reads the newest `core.log` and our module log for hook failures (FAIL) (Phase 2).

## Compatibility notes to adopt (guide-compat)

- [x] RivaTuner (RTSS) needs Detours hooking; Special K: `UseCrashHandler` off (guide-compat at 1.0.0; it no longer says
      `--extdbg`); never as administrator (we already say so). `check-setup.ps1` prints an INFO line for each when its
      process runs: "if you have problems, close it and try again", with upstream's setting (Phase 2). Malwarebytes'
      AMSI: not in 1.0.0's guide-compat; no check.

## Keys and settings

- [x] **F7 is Fahrenheit's settings screen**, and FFX-60fps also uses F7: said in README-zip (Controls), README.md,
      INSTALL-ALPHA.md, setup.md, TESTING.md and the release template; F8 stays ours (Phase 2). F7 in the headset is
      untested: on the owner's list below.
- [ ] Opportunity: Fahrenheit's game-styled settings UI (`FhSettingProvider` with the FFX-styled renderer,
      `docs/design/settings.md`) for the "simple player settings page" backlog item. Deferred (below).

## Fahrenheit's rules for mod authors (fh-compliance, 0.2.0-alpha.1)

Branch `fh-compliance`, 20 Dec 2026. Upstream's guides for mod authors at v1.0.0 (`docs/guides/guide-error-reporting.md`,
`guide-distribution.md`, `guide-compat.md`, `guide-install.md`, `guide-support.md`; `docs/design/install-structure.md`,
`mod-structure.md`, `manifests.md`, `state.md`, `startup.md`), checked item by item. `tests/pins.py`, section
"fh-compliance", pins each.

- [x] **Ship the mod's pdb** (guide-distribution, mod-structure: "required to properly analyze crashes"). `ffxvr.pdb` is in
      the release zip and the mod manager's zip, and `install-mod.ps1` installs it next to `ffxvr.dll` (build-mod's
      deploy already copied it). No personal paths: `ffxvr.csproj` sets `PathMap` (the repository root to `/_/`) and
      `EnableSourceLink=false`; the native project links with `/PDBALTPATH:%_PDB%` (it embedded the full
      `bin\Win32\Release\ffxvr_native.pdb` path before). `package-release.ps1` refuses to package on the builder's user
      folder or a `\Users\` path in any file of the mod folder (`openxr_loader.dll`, prebuilt by Khronos: a note only),
      or a drive-rooted pdb path in our DLLs, and prints what it scanned.
- [x] **Ship the native DLL's pdb too** (fh-polish, 0.2.0-alpha.2). `ffxvr_native.pdb` is in both zips, `install-mod.ps1`
      installs it next to `ffxvr_native.dll`, `build-mod.ps1` deploys it. An MSVC pdb holds more paths than a portable one:
      the compiler maps the repository root to `/_/` (`/pathmap`), and since MSVC's linker cannot map its own (its working
      folder, the object files, its command line) `build-mod.ps1` builds the native project through a drive letter of its
      own (`subst`, taken away after the build); no embedded manifest (its temporary file under `%TEMP%` was named in the
      pdb); no `/Brepro` (it would fix `__DATE__`). `package-release.ps1` builds with `-Rebuild`, reads the pdb stream by
      stream (MSF blocks joined up), refuses the user folder, any `\Users\` path and the repository's folder in our files,
      and lists the folders the native pdb names. What it can still name, and the size: `docs/release.md`, "No personal
      paths". Not built or measured here (no MSVC): on the owner's list in Phase 3.
- [x] **No exception handlers or error reporting of our own** (guide-error-reporting), the part about handlers we
      install: the managed `UnhandledException` / `FirstChanceException` subscriptions (`crash_log.cs`) and the native
      CRT handlers (`_set_invalid_parameter_handler`, `std::set_terminate`, `_set_purecall_handler`, `signal(SIGABRT)`:
      `crash_hooks_install`) are developer-only: `diag_crash_lastwords` (default 0, F8 > Developer > Logging & status,
      next launch; `set-logging.ps1` Release 0, Dev 1). Off, neither DLL installs anything; the native flag rides on
      `ffxvr_log_config`'s first argument (value 2) before `ffxvr_init`. There was never a `SetUnhandledExceptionFilter`
      or a vectored handler (a pin keeps it so). The six `__try` blocks: not in this round (below, "Deferred").
- [x] **`--extdbg` never in production** (guide-error-reporting). No player doc advises it; `docs/setup.md` and
      INSTALL-ALPHA name it only as "never in normal play" (a pin checks every doc and script).
- [x] **Logs in the session's logs folder** (install-structure, "logs": one folder per session, one log per module plus
      the framework's; zip the folder for a bug report). Ours: `ffxvr_diag.log`, `ffxvr_native.log`, `ffxvr_trace.log`,
      `ffxvr_stacks.log`, `ffxvr_frame.log`, `ffxvr_frame_auto.log`, `ffxvr_cbdump_NN.txt` go to
      `<fahrenheit>\logs\<yyyyMMdd_HHmmss>\` (found by `log_dir.cs`, handed to the native DLL by `ffxvr_log_dir`, ABI 80,
      before its first line); `.prev.log` rotation removed. Assets stay in the mod folder; the captures follow the logs since
      0.2.0-alpha.2 (below). `run-ffx.ps1`
      zips the session's folder, `check-setup.ps1` reads it, the docs say "send the zip of the session's folder".
- [x] **RivaTuner, Special K, administrator** (guide-compat): the Detours setting, `UseCrashHandler` off, mainline Special
      K not UnX, never elevated: in `check-setup.ps1`'s notes (and a FAIL for a `RUNASADMIN` compatibility flag on
      `FFX.exe` or `fhstage0.exe`), README.md, the zip's README, `docs/setup.md`.
- [x] **Distribution layout and never Fahrenheit's DLLs** (guide-distribution): `dist\ffxvr.zip`, one `ffxvr\` folder
      with the manifest, json files, DLL, pdb and our supplementary files, for the mod manager; the packaging refuses a
      Fahrenheit file. `docs/release.md` says what a manager user loses.
- [x] **Settings in global state** (state.md: "never store your mod's data ... in arbitrary other files"; the module's
      global state file is "used as it deems fit", its format not prescribed). Done in 0.2.0-alpha.1 (branch
      settings-state) for the settings: the text that was `ffxvr.ini` (every key, the hand calibration and the tuned
      grips among them) lives in `<fahrenheit>\state\global\ffxvr\FFXVR.FFXVRModule` under a `[settings]` header
      (`src/managed/settings_state.cs`). Facts from 1.0.0 it rests on: the path (`src/core/paths.cs` `get_for_module`,
      L121-122, the folder made at L132), opened once before `init` with `OpenOrCreate`, read-write, `FileShare.ReadWrite`
      (`src/core/mods.cs` L58-62), never flushed or closed by the framework (state.md; nothing else in `src` touches
      it). F8 stays the one editor (F7 is not used); the save timing and the hand-edit reload are unchanged; the first
      start moves `mods\ffxvr\ffxvr.ini` in once and renames it `ffxvr.ini.migrated`; a damaged file is kept as `.bad`;
      every tool finds the file through `tools\paths.ps1` `Get-FfxvrSettingsFile`. `bone_labels.txt` and the captures:
      done in 0.2.0-alpha.2 (the next item).
- [x] **The player's own data in the state folder, not the mod folder** (fh-polish, 0.2.0-alpha.2; state.md, and the mod
      folder is the mod's install: the mod manager copies over it, `-Uninstall -Purge` deletes it). Inventory of what was
      written into, or made by the player in, `mods\ffxvr\`: own hand packs (`hands\<pack>\` but `generic` and
      `generic-glove`; import-hands), `fmvdepth\` (the converter: `.fvd`, `manifest.json`, `convert.log`, `preview\`,
      `PRIVATE-do-not-share.txt`), `bone_labels.txt` (developer), the developer captures (`img_*.bmp`, `od_*_img_*.bmp`,
      `seq_*.bmp`, `ui_atlas_*.dds`, `battle_atlas.dds`, `ffxvr_bones_*.bin`), the logs when no session folder is found,
      the old `ffxvr.ini*` files; no cache of ours is there (the converter's environment is in `%LOCALAPPDATA%\ffxvr\`).
      Now: own hand packs, `fmvdepth\` and `bone_labels.txt` in `<fahrenheit>\state\global\ffxvr\` (the folder Fahrenheit
      1.0.0 makes per mod for the global state file: `src/core/paths.cs` `get_for_module`, named after the mod id; nothing
      in `src/` of Fahrenheit, its mod manager or its launcher deletes, lists, copies or hashes anything under `state\`: the
      manager's only deletes are its own temporary folders, the save-set hash is built from manifest ids; only the module's
      state file is opened there, by its full name, so subfolders are never looked at), found from the global state file's
      name (`src/managed/player_data.cs`) and given to the native DLL (`ffxvr_data_dir`, ABI 81). Read there first, then in
      the mod folder; a pack in both places: the own copy. The pack folders and `fmvdepth\` are moved there at every start
      (one rename each, never over an existing folder, nothing copied or deleted; what moved: one line in the module log
      and `ffxvr_diag.log`); `bone_labels.txt` is not moved (a file's rename to another drive would be a copy and a
      delete): the mod folder's is read until the first save writes the state folder's, and `-Purge` keeps it. The
      captures go into the session's logs folder with the logs. Stays in the mod folder: the shipped packs and the optional
      art pack (`art\`: distributed content from a separate download that `Install.cmd` copies; not made by the player),
      and the old `ffxvr.ini.migrated` files (named by `Check setup.cmd`; `-Purge` deletes them). Tools: `Get-FfxvrPlayerDir`,
      `Move-FfxvrPlayerData`, `Get-FfxvrPlayerData` in `tools\paths.ps1` (`selftest-paths.ps1` and `tests/pins.py` run the
      first's cases); `-Uninstall -Purge` keeps the player's own folders under `hands\` too and says where the state
      folder's data is. Not run on Windows yet: on the owner's list in Phase 3.

## Phase 3: verify after the move (the owner's tests)

The owner built Phase 1 and ran it in the headset on Fahrenheit 1.0.0 (18 Dec 2026): every init hook went in and the
game runs. Phase 2's scripts were written without PowerShell at hand (read, and checked by `tests/pins.py`'s static
checks).

**Verified so far (20 Dec 2026, the owner, in the headset, on his setup: Quest 3, Virtual Desktop, RTX 3080 Ti; the
build with fh-compliance and settings-state):**

- `Check setup.cmd` on the real Windows PowerShell 5.1: no FAIL line.
- All 19 of the mod's start-up hooks in (the hook guard's check).
- About 90 fps in the headset.
- Overdrives with the sword in hand: Tidus's Swordplay, Lulu's Fury, Auron's Bushido.
- FFX VR's logs in Fahrenheit's session folder (`logs\<session>\`).
- The settings moved from `ffxvr.ini` into the global state file: 263 keys.

**Still untested** (not to be claimed in the release notes until done): Fahrenheit's intro; F7, flat and in the
headset; the save screen and loading an old save; `import-steam-saves.ps1`; FMVs flat and in 3D; blitzball; the VR
controllers at startup without a PC pad; the GitHub #4 fix after F8 has been opened; `Make my hands.cmd` and
`Make 3D movies.cmd`; an install from the packaged zip; `Install.cmd` with the mod manager open; the winget x86 case
(the x86 .NET runtime beside the SDK, below); `ffxvr.zip` through the mod manager. Nothing else in the list below has
been run either, unless it is ticked or marked "20 Dec".

The checklist, first for Phase 2:

- [ ] `powershell -NoProfile -ExecutionPolicy Bypass -File .\tools\selftest-paths.ps1` (read-only, no network, a few
      seconds): every line PASS, and "0 FAIL" at the end. It runs the version policy, the Visual C++ comparison, the
      load order's lines and the override's "full path" test over the same case tables as `tests/pins.py`, on the real
      Windows PowerShell 5.1, and then lists what the detection finds on the PC (four rows): compare those with what
      is installed.
- [x] `Check setup.cmd` on the PC as it is: the Fahrenheit folder and version (PASS), the four ".NET and Visual C++"
      rows, "Hooks" (PASS, with "all N of its start-up hooks are in"), "Crash logs", "Other tools". (20 Dec: no FAIL,
      on Windows PowerShell 5.1; 19 hooks in.)
- [ ] `Install.cmd` with everything there: installs, `'ffxvr' already in mods\loadorder`. With Fahrenheit's mod manager
      open: refuses. With `-NonInteractive` and something missing: no question, nothing installed.
- [ ] `Install.cmd` on a Fahrenheit alpha (a copy): stops with the update steps and changes nothing.
- [ ] The offer, if a PC without one of the four can be had (or a test PC): the list, `y`, winget's messages (readable
      progress bars), the second look. `winget show` for the four ids.
- [ ] **The x86 .NET runtime beside the SDK** (the case that could not be checked here): remove the x86 .NET 11
      runtime, keep the SDK (and the x64 runtime), run `Install.cmd`, say yes. Either winget installs the x86 runtime
      and the install goes on, or (if winget takes the SDK or the x64 runtime for it and installs nothing) the output
      ends with one line ".NET 11 x86: NOT installed: ..." that names the download page, and the install stops with
      the same page. Send the whole output either way.
- [ ] `Install.cmd -Force` on the alpha copy: still stops, and says that `-Force` does not change that.
- [ ] A `mods\loadorder` with `ffxvr ` (a space after it) and another mod's line: `Check setup.cmd` says FAIL for the
      load order; `Install.cmd` adds no second line and writes that line again as exactly `ffxvr`, in the place where
      it was (the other mod's line is not touched); then `Check setup.cmd` says PASS. The same with a blank line in
      the file: FAIL, then gone after `Install.cmd`.
- [ ] `Install.cmd -NonInteractive` from a terminal: no "Press any key" at the end, and `echo %ERRORLEVEL%` (in cmd) is
      0 after an install and 1 after a stop. A double-click still waits for a key. From a folder whose path has a
      space and an `&` in it too.
- [ ] `Play.cmd`: the game starts (the game's full path as the argument), the logs are collected under
      `fahrenheit\...` as before, and a run with a crash log copies its `.log` and no `.dmp`.
- [ ] Fahrenheit in a folder of its own with `FFXVR_FH_DIR` (optional): Install, Check setup, Play.
- [ ] The mod manager once (optional): Mods > Install Mod with `ffxvr.manifest.json`, Play from the manager.
- [ ] F7 with the headset on: where Fahrenheit's settings screen shows.

- [ ] Build (`tools/build-mod.ps1`), package (`tools/package-release.ps1`), install from the zip on a PC with only the new
      requirements, `Check setup.cmd` all PASS.
- [ ] (20 Dec: hooks all in, 19 of 19; about 90 fps; F7 not tried yet.) The game starts through `Play.cmd`; the FFX VR
      window (F8) and Fahrenheit's (F7) both open; the log has no hook
      failures (the launch lines: xipad, res-fix, the row and bar patches).
- [ ] Headset: first person, a battle, a menu panel, an FMV on the screen (and in 3D with depth), blitzball's screen.
      (20 Dec: battles with the overdrives above; the FMVs and blitzball not yet.)
- [ ] The VR controllers at startup with no PC controller (xipad), on Quest/VDXR and, if a tester can, the Steam Frame.
- [x] Overdrives: Lulu's circles, Auron's targets with the sword, Tidus's swing with the sword. (20 Dec, in the headset.)
- [ ] Saves: Fahrenheit's save screen, `import-steam-saves.ps1`.
- [ ] A forced crash (developer) reaches upstream's error log, and ours only with `diag_crash_lastwords=1`.
- [ ] (20 Dec: the logs are in the session folder; the rest not yet.) fh-compliance (0.2.0-alpha.1): build (the MSVC and dotnet lines listed in the branch's report); `package-release.ps1`
      passes its path scan and prints `ffxvr_native.pdb` and `/_/...ffxvr.pdb` as the pdb paths; install from the zip
      (`ffxvr.pdb` beside `ffxvr.dll`); one run: `ffxvr_diag.log` and `ffxvr_native.log` in
      `fahrenheit\logs\<session>\` beside `FFXVR.FFXVRModule.log` (its first line says so), nothing new of them in the
      mod folder, `Play.cmd` names and zips the folder; `Check setup.cmd` shows "Session logs"; `ffxvr.zip` through
      the mod manager (*Mods > Install Mod*) into a copy of the setup, the mod enabled there, Play.
- [ ] (20 Dec: (1) the move seen: 263 keys moved; (2) to (10) not yet.) settings-state (0.2.0-alpha.1): (1) **the move**: an install with your `ffxvr.ini` and no
      `state\global\ffxvr\FFXVR.FFXVRModule` (or an empty one): `Check setup.cmd` says "still in the old ffxvr.ini";
      one start: F8 shows your values, the module log and `ffxvr_diag.log` have the "moved ffxvr.ini (N keys)" line, the
      mod folder has `ffxvr.ini.migrated` and no `ffxvr.ini`, the state file starts with `[settings]` and holds the
      ini's text; `Check setup.cmd` says "in Fahrenheit's global state ... moved there from ffxvr.ini". (2) **saving**:
      change a slider, wait 2 s, quit; restart: kept; also quit within the 1 s debounce (the exit flush). (3) **both**:
      copy `ffxvr.ini.migrated` back to `ffxvr.ini`, start: the state file's values win and the log says the ini is
      ignored. (4) **hand edit**, game closed: change a value in Notepad, start: it is used. (5) **while running**:
      Notepad on the state file (does it open? can it save? either way the game must not lose settings);
      `set-logging.ps1 -Profile Verbose` refuses; `Check setup.cmd` reads it. (6) `set-logging.ps1 -Profile Dev` then
      `-Profile Release` with the game closed, before and after the move (the right file each time, one `.set-logging.bak` next to
      it). (7) **reset**: rename the state file with the game closed: defaults, and a new file at the first change.
      (8) **damaged**: put a few NUL bytes in a copy (a hex editor) with the game closed: one start, `.bad` beside it,
      amber line in F8, defaults. (9) `Install.cmd` over the install and `-Uninstall` / `-Uninstall -Purge`: the state
      file is untouched and named in the output. (10) `selftest-paths.ps1`: the three new case tables PASS.
- [ ] fh-polish, the native pdb (0.2.0-alpha.2): `tools\build-mod.ps1 -Rebuild`: its log says
      `[native] building through W: (subst ...)` (or another letter), builds, prints `ffxvr_native.pdb <N> bytes`, and
      `subst` afterwards lists no such drive. Then `tools\package-release.ps1`: `[paths] none found`, the line for
      `ffxvr_native.pdb` says "its streams read whole", and its "folders named in it" list holds only the drive letter,
      `_\src\...`, Program Files and Microsoft's own build folders: send that line. Optional, with LLVM installed:
      `llvm-pdbutil dump -modules -il -symbols ffxvr_native.pdb` shows no folder of yours.
      Install from the zip: `ffxvr_native.pdb` beside `ffxvr_native.dll`. Note the pdb's size for `docs/release.md`.
- [ ] fh-polish, the player's own data (0.2.0-alpha.2). **Back up first**: copy `<game>\fahrenheit\state\global\ffxvr\`,
      `<game>\fahrenheit\mods\ffxvr\hands\` and `<game>\fahrenheit\mods\ffxvr\fmvdepth\` somewhere outside the game folder.
      (1) `selftest-paths.ps1`: the `Get-FfxvrPlayerDir` cases PASS, and the "your own data" line. (2) Deploy (build-mod),
      start once: the module log has "data: moved your own data ... hands\<yours>\, fmvdepth\" (and `ffxvr_diag.log` the
      same line); the mod folder's `hands\` has only the two shipped packs, `state\global\ffxvr\` has `hands\` and
      `fmvdepth\`; F8 > Hands lists your pack (its tooltip says "in Fahrenheit's state folder"), and it draws; an FMV with
      depth plays in 3D (F8 > Movies). (3) Restart: no "moved" line, nothing "left". (4) Put a copy of a pack back into the
      mod folder's `hands\` under the same name: one "in both places" line, the state folder's copy is used; at the next
      start a "left in the mod folder ... already has one" line, and that copy is not touched. (5) `Make my hands.cmd` with
      a new name: written to `state\global\ffxvr\hands\<name>\`, rescan finds it. (6) `Make 3D movies.cmd`: finished videos
      skipped (it writes into the state folder's `fmvdepth\`). (7) `Check setup.cmd`: "Own hands", "3D movies", "Your
      data" name the state folder. (8) `Install.cmd -Uninstall -Purge` on a copy of the setup with an own pack left in the
      mod folder: that pack, `fmvdepth\` and the state folder stay; the output names them. (9) A developer capture (F8 >
      Developer > Captures > Dump UI atlases): the `.dds` lands in `logs\<session>\`; `Play.cmd` notes the pictures.
- [ ] Every scratch suite chain (`resfix_chk/run_all.sh --suites`, `odsword_chk`, `extras_chk`, `setup_chk`, `xipad_chk`,
      `xrbind_chk`), with the pins for ".NET 10" and the Fahrenheit version updated.

## Deferred (0.2.x or later)

Not part of the move. Each waits for a reason given here.

- **An F7 settings page for FFX VR** (Fahrenheit's settings API, `FhSettingProvider`), and F7 placed on the virtual
  screen in the headset. In 1.0.0 a mod cannot write its own setting values (the setter is internal) and cannot see
  when the F7 screen is open (its open / close events are internal); the choice types changed on upstream's main right
  after 1.0.0 (#456). 1.1.0 ships the new choice types (so a page would build against 1.1 and need it), but the setter
  and the events are still internal, and F7 now pauses the game (#467), which makes it less useful for tuning VR
  comfort while playing. Until then F8 stays the one place for our settings.
- **Removing `fh_dpi_fix`** (the ini key and its Developer row). It does nothing on 1.0: Fahrenheit turns ImGui's DPI
  scaling off itself (#376).
- **Replacing the two guarded reads that can really fault, then dropping all six `__try` blocks.** `guarded_read_xy` and
  `guarded_read_floats` read CPU pointers of mapped D3D11 buffers that the driver may have unmapped; the other four
  read memory that is checked first or never unmapped. Move the two onto the copy that goes through the kernel
  (`fr_kernel_copy`), then remove the six blocks with no new crash path. Under stage 0 a fault inside them writes a
  crash log and a dump before our handler runs; that does not make them acceptable: Fahrenheit's guide asks mods not to
  install SEH handlers at all, so they go (not in 0.2.0-alpha.1's compliance round, which only marks them).
- ~~**Shipping `ffxvr.pdb`.**~~ Done in 0.2.0-alpha.1 (above). ~~**Shipping `ffxvr_native.pdb`.**~~ Done in
  0.2.0-alpha.2 (fh-polish, above: `/pathmap`, the build through a drive letter of its own, the scan of the pdb's streams).
- ~~**Settings in Fahrenheit's places.**~~ The settings: done in 0.2.0-alpha.1 (above, global state); `bone_labels.txt`,
  the own hand packs and the FMV depth: done in 0.2.0-alpha.2 (above, the state folder). Still to do: later sections of
  the state file for data that is not a setting (the VR menu panel's place, calibrations), once a reason comes; the file's `[settings]` header leaves room for them. A few pre-play
  choices may move to an F7 page once mods can set and save values there (the F7 item above).
- ~~**`_NO_DEBUG_HEAP=1` for the game.**~~ Done upstream in 1.1.0 (#457: stage 0 sets it). On 1.0.x stage 0 starts the
  game as a debugger, which turns the Windows debug heap on; `run-ffx.ps1` does not set it there, so the performance
  numbers stay comparable, and 1.1.0 is the recommended fix. It is not expected to change FFX-60fps's startup crash with its
  CFG-MENU row on (the debug heap only adds the first, handled fault): `CFG-MENU=0` is the fix there (`docs/setup.md`,
  "Frame rate: the FFX-60fps mod").
- ~~**A standalone mod zip for Fahrenheit's mod manager.**~~ Done in 0.2.0-alpha.1: `ffxvr.zip` (above).
- **Linux / Proton.** Upstream documents it; we do not test it. The tools are Windows PowerShell.
- Also: finding Fahrenheit automatically outside the game folder (today: one override); starting through `fhstart`;
  retiring `import-steam-saves.ps1` and `install-texture-pack.ps1` in favour of the manager's own "Transfer Saves from
  Vanilla" and "Import Legacy EFL Mod"; exact prologue pins for the load hooks (their first bytes are recorded in
  `docs/exe-analysis.md` section 26; by decision they are not pinned); comments in the code that say "0.1.0-alpha.3"
  for work that first ships in 0.2.0-alpha.1.

## Questions for upstream

To ask in Fahrenheit's #mod-help (its error-reporting guide prefers that to GitHub issues), as facts and questions:

1. **Frame-based `__try`.** The guide says never to install your own exception handlers (SEH/VEH). FFX VR installs no
   vectored handler and no unhandled-exception filter, but has six frame-based `__try` / `__except` blocks around reads
   that are checked first (and one interlocked write). Stage 0 sees the first-chance exception before them anyway. Does
   such a block count? (We plan to remove them either way: "Deferred".)
2. **Our own last-words logging** (developer-only and off by default since 0.2.0-alpha.1). The managed
   unhandled-exception and first-chance log lines and the native CRT handlers write to our own log. A fail-fast exit
   (0xC0000409) reaches stage 0 only as a second-chance event, which it skips, so it leaves no crash log: ours was then the
   only trace. Could stage 0 log second-chance fail-fasts, so that a developer needs no handler of his own either?
3. **The commit stops at the first hook that fails** (`chain_finalize`), and since #414 every mod's hooks are applied
   before the runtime's own. One failing hook of any mod then leaves the runtime's hooks out (saves, file loading, the
   overlay), and `boot()` does not look at the result. Reported as a fact; we guard our side (the hook guard).
4. **The settings API.** A public way for a mod to set its own setting's value (or a two-way binding), public open /
   close events (or an `is_open`) for the F7 screen, and a way to open it from a mod or a pad. In more detail (0.2.0-alpha.1
   moved our settings into our global state file meanwhile; F8 stays our editor until these are answered):
   - a public way for a mod to **set and save** its own settings (in 1.0.0 `set` is internal and the file is written
     only when the F7 screen closes), so that F8 in the headset and F7 can edit the same value;
   - a public **open / close event**, or an "is open" state, for the F7 screen, and a way for a mod (or a gamepad
     button) to **open** it: in the headset the keyboard is out of reach;
   - will F7 be **limited to the main menu** (the TODO in `src/runtime/gui/settings.cs`)? Then in-game tuning stays in
     F8 for good;
   - ~~**when do the reworked choice settings ship** (#456, merged after 1.0.0)?~~ In 1.1.0;
   - may **tools read and write a module's global state file while the game is closed**, and are its **location**
     (`state\global\<mod id>\<module type>`) and "format chosen by the mod" **stable** across 1.x? Our setup check and
     logging script read and edit ours (with the game closed; reading only while it runs).
5. **The Visual C++ check in the mod manager** compares major, minor and build one by one, so a later 14.60 with a
   build number below 37029 (37025 in 1.1.0) would be reported as too old. (We compare them as one version.)
6. **A mod's own log and config paths.** `FhModulePaths` and `FhFinder.Logs` are internal: is there a public way for a
   mod to put its own files into `logs\<session>\` and `config\`? (0.2.0-alpha.1 finds the session folder itself: the
   newest `logs\yyyyMMdd_HHmmss` holding its module log, named between the process's start and now. A public property would replace
   that search.)
