# Changelog

All notable changes for players. Versions follow [Semantic Versioning](https://semver.org/); the
`-alpha.N` releases are tested on one setup only (Quest 3, Virtual Desktop VDXR, RTX 3080 Ti).

## 0.3.0-alpha.1 - 30 December 2026

Smoother battles and a 3D cinema screen you can call up at any time. The first battle no longer pauses as it starts, and
the big 3D screen from blitzball now comes up on demand in cutscenes and battles: hold it to move or resize it, and read
its subtitles just in front of the picture. Also new: the eye height in first person and the floating panel's height and
tilt (requests in GitHub issues #6 and #7), Fahrenheit 1.1.0 as the recommended version, and a second FFX-60fps setting
for VR.

**Requires** FINAL FANTASY X/X-2 HD Remaster (Steam, after the 1 October 2026 patch), **Fahrenheit 1.1.0**
(`fahrenheit_release_windows_v1.1.0.zip`, the Windows zip; 1.0.x also works), the **.NET 11 runtime** and the **Visual
C++ Redistributable 14.52.37029 or later** (x86 required, x64 recommended; `Install.cmd` offers to install what is
missing), and an OpenXR headset (tested: Quest 3 with Virtual Desktop's VDXR at 90 Hz and FFX-60fps at `fps=90`, with
`CFG-MENU=0` and `PERF-002=0`).

**Updating from 0.2.0-alpha.2 (or 0.2.0-alpha.1):** close the game, extract the new zip and double-click its
`Install.cmd`. Your settings are kept, and your Fahrenheit 1.0.0 keeps working. With FFX-60fps installed, `Install.cmd`
now also offers `PERF-002=0` (below). Fahrenheit 1.1.0 is optional but recommended; to update it (your saves, settings
and mods are kept):

1. Close the game. Delete the folder `<game folder>\fahrenheit\bin`. Only `bin`.
2. Download `fahrenheit_release_windows_v1.1.0.zip` from Fahrenheit's releases page (the Windows zip, not the Linux one)
   and extract it into `<game folder>\fahrenheit\`, so that its `bin` folder becomes `<game folder>\fahrenheit\bin`.
3. Double-click FFX VR's `Install.cmd` again, then `Check setup.cmd` (its Version line: a release FFX VR is tested
   with), then `Play.cmd`.

(From 0.2.0-alpha.1, your own hand packs and 3D movie data also move into Fahrenheit's state folder at the first start,
as 0.2.0-alpha.2 describes.)

**Updating from 0.1.0-alpha.2 or older:** Fahrenheit has to be updated too. Your saves, settings and other mods are kept.

1. Close the game. Delete the folder `<game folder>\fahrenheit\bin`. Only `bin`.
2. Download `fahrenheit_release_windows_v1.1.0.zip` from Fahrenheit's releases page and extract it into
   `<game folder>\fahrenheit\`, so that its `bin` folder becomes `<game folder>\fahrenheit\bin`.
3. Extract the new FFX VR zip and double-click its `Install.cmd`. It offers to install what Fahrenheit needs.
4. Double-click `Check setup.cmd` (no FAIL lines), then `Play.cmd`.

### What's new for players

- **The 3D cinema screen on demand** (requested in issue #6). The big 3D screen from blitzball (the game's own camera,
  in 3D) now comes up whenever you want it: **right grip + left stick click**, **Delete**, or F8 > View > "3D cinema
  screen". The same again, or the view switch, takes you back to exactly the view you were in. In battles it shows the
  battle camera; menus, movies and the save screen stay on the flat big screen as before. It is not saved: each start
  begins in your usual view.
- **Hold the cinema screen.** While it is up, squeeze a grip (a short buzz) and push that hand's stick up / down to move
  the screen farther / nearer; hold both grips and move your hands apart / together to make it bigger / smaller (up to
  16 m wide and 12 m away). It keeps its size and distance when you let go. A quick squeeze is still LB / RB, sent when
  you let go; while you hold the screen your character does not walk and the view does not turn. Not in blitzball,
  menus, the sphere grid or save screens. F8 > Movies > "Grab the screen" turns it off.
- **Your hands on the cinema screen**, in front of it at the controllers (F8 > Hands > "the 3D cinema screen"; not in
  battle).
- **More depth on the cinema screen:** up to 6 (it was 3), with a slider next to its switch in F8 > View. The far
  background is never pushed past what your eyes can look at comfortably, so on a big screen the depth it really uses can
  be lower than the slider: F8 shows it next to the slider. A smaller screen, or more pop-out, gives rounder 3D.
- **The game's text on the cinema screen** (F8 > View > "Cinema text"): subtitles, text boxes and the battle window now
  sit a little in front of the picture, so they are easy to focus on and the characters stay behind them ("in front (m)"
  sets how much). Or "on the floating panel", or "in the picture" as before. Blitzball's scoreboard and radar go with the
  text.
- **Eye height with "follow the head"** (issue #6): F8 > View > First person has "Eye offset from the head" (lower it if
  you feel too tall), "forward" (with "full head bone") and "Head smoothing". A fresh install now starts with no head
  smoothing (1.00, it was 0.35); an update keeps your value (0.35 unless you changed it: 1.00 is no smoothing).
- **The floating panel's height and tilt** (issue #7): F8 > View > Panels > "Panel height (m)" and "tilt (deg)". Raise
  it if the battle status or the dialogue box sits too low; a tilt tips its top toward you. At 0 and 0 it is where it was.
- **The controls picture** (`docs\img\controls-chords.png` in the zip) has the cinema screen's switch, grab and resize.
- **Fahrenheit 1.1.0 recommended**, 1.0.x still works (the update above is optional). Under 1.1.0 the game runs without
  Windows' debug heap, its mod manager no longer leaves stray lines in `mods\loadorder`, and F7 (Fahrenheit's settings)
  pauses the game while it is open. `Install.cmd` and `Check setup.cmd` accept 1.0.x and 1.1.x; on 1.0.x they show the
  update steps as a note. The developer has played on 1.1.0 for a week.
- **FFX-60fps: `PERF-002=0` for VR.** FFX-60fps's PERF-002 row (on by default) steps the frame rate down, 90 to 60, when
  it thinks the PC can't keep up. In VR it mistakes the headset's frame pacing for that: on the developer's PC it blamed
  "a frame cap outside the game" and held 60 fps through battles. Set `PERF-002=0` in the `[rows]` section of
  `fps60.ini`, next to `CFG-MENU=0`. `Install.cmd` now asks once for both ("Set CFG-MENU=0 and PERF-002=0 in fps60.ini
  now? [y/N]", naming only the ones still on; it backs the file up first; `-SetFps60Perf002Off` for a script), `Check
  setup.cmd` checks it, and `tools\game-settings.ps1 -Profile vr -Fps 90` sets it (`-Profile flat` gives yours back).
- **Stutter in bug reports.** The log (`ffxvr_diag.log`, in the logs `Play.cmd` collects) now notes frames that took over
  25 ms with their slowest step, and marks stretches of many in a row: send it when something stutters. The threshold is
  the `hitch_ms` setting (F8 > Developer > Logging & status, "hitch watch"; 0 turns it off). Short GPU spikes in battles,
  during spells, are noted there too. Both are diagnostics only: they change nothing in the game.

### Fixes

- **The first battle of a session no longer pauses** for about a tenth of a second as it starts: the mod's battle hooks
  now go in at startup, during the logos.
- **Fewer late frames:** the mod does less work every frame in first-person battles and while carrying a sphere. In one
  session measured on the developer's PC after these changes, frames more than 2 ms late were about half as frequent as
  before (6 in 1000, from 13 to 22), and frames a whole frame late less than half (2 in 1000, from 5 to 11). That is one
  session on one PC: a small improvement, not a promise.

### Known issues

- On the cinema screen, scenery close to the camera can still come in front of the text, and with the screen's automatic
  depth off nothing keeps the picture behind it.
- While the cinema screen is up in a battle, a face button pressed at the same moment as a quick grip squeeze (LB / RB)
  can be lost.
- With the experimental "Aim spell effects at your eyes" on, some battle effects may now run at FFX-60fps's own pace
  (faster at 90 fps) from the start of a session; untick it to compare.
- F7 (Fahrenheit's settings) is untested in the headset: use it on the monitor.

## 0.2.0-alpha.2 - 22 December 2026

Better Fahrenheit 1.0.0 compatibility: FFX VR now follows more of Fahrenheit's rules for mods (its native debug file
ships, your own hands and 3D movie data live in Fahrenheit's state folder, every direct patch is documented, and the
culling toggles switch safely). And FFX-60fps no longer has to be an older version: use its latest release, with one
setting.

**Requires** the same as 0.2.0-alpha.1: FINAL FANTASY X/X-2 HD Remaster (Steam, after the 1 October 2026 patch),
**Fahrenheit 1.0.0** (`fahrenheit_release_windows_v1.0.0.zip`; a later 1.0.x also works), the **.NET 11 runtime** and the
**Visual C++ Redistributable 14.52.37029 or later** (x86 required, x64 recommended; `Install.cmd` offers to install what
is missing), and an OpenXR headset (tested: Quest 3 with Virtual Desktop's VDXR at 90 Hz and FFX-60fps at `fps=90`).

**Updating from 0.2.0-alpha.1:** close the game, extract the new zip and double-click its `Install.cmd`; Fahrenheit stays
as it is. At the first start your own hand packs and 3D movie data move into Fahrenheit's state folder by themselves.

**Updating from 0.1.0-alpha.2 or older:** Fahrenheit has to be updated too. Your saves, settings and other mods are kept.

1. Close the game. Delete the folder `<game folder>\fahrenheit\bin`. Only `bin`.
2. Download `fahrenheit_release_windows_v1.0.0.zip` from Fahrenheit's releases page and extract it into
   `<game folder>\fahrenheit\`, so that its `bin` folder becomes `<game folder>\fahrenheit\bin`.
3. Extract the new FFX VR zip and double-click its `Install.cmd`. It offers to install what Fahrenheit 1.0 needs.
4. Double-click `Check setup.cmd` (no FAIL lines), then `Play.cmd`.

### What's new for players

- **FFX-60fps: its latest release, with `CFG-MENU=0`.** The game closing at a white window at startup with FFX-60fps
  installed comes from FFX-60fps's CFG-MENU row (its own rows in the game's Config page, on by default): under
  Fahrenheit those rows start too early, before the game itself has started, and the game closes. Set `CFG-MENU=0` in
  the `[rows]` section of `fps60.ini` in the game folder. What you lose: FFX-60fps's rows in the game's Config page; its
  settings stay in `fps60.ini`. Tested with FFX-60fps 0.13, Fahrenheit 1.0.0 and FFX VR 0.2.0-alpha.1 at `fps=90` on the
  developer's setup. This replaces the advice to use FFX-60fps pre-release 0.4 (thanks to the tester on issue #3, whose
  finding led to the cause). FFX VR itself is not in the crash path.
- **`Install.cmd`** explains this when FFX-60fps is installed with CFG-MENU on, and asks "Set CFG-MENU=0 in fps60.ini
  now? [y/N]". Only on `y` does it change `fps60.ini`: it copies the file to `fps60.ini.ffxvr-bak` first (once), then
  changes or adds that one line and leaves the rest of the file as it was. For a script, `install-mod.ps1
  -SetFps60CfgMenuOff` is the yes; with `-NonInteractive` alone it only prints the advice.
- **`Check setup.cmd`** checks the line: PASS when CFG-MENU is off, WARN when it is on or not set, with the fix. Its
  advice for a crash in FFX-60fps names `CFG-MENU=0` first.
- **`tools\game-settings.ps1 -Profile vr -Fps 90`** sets `CFG-MENU=0` too; `-Profile flat` keeps it off.
- **`Check setup.cmd` no longer warns about V-Sync when it is already off.** The game writes `VSync=Off`, which the
  check did not count as off.
- **`ffxvr_native.pdb` now ships too**, next to `ffxvr_native.dll` (both zips; `Install.cmd` installs it), so a crash
  inside the native half can be read from Fahrenheit's crash dump as well. It names no folder of the PC that built it.
- **Your own hands and 3D movie data move out of the mod folder**, into FFX VR's folder in Fahrenheit's state folder,
  next to your settings: `<game folder>\fahrenheit\state\global\ffxvr\hands\` and `...\fmvdepth\`. That is where Fahrenheit
  wants a mod's data, and no install, update, mod manager or uninstall touches it. At its first start FFX VR moves them
  there (renamed: nothing is copied or deleted; one it cannot move stays where it was and still works), and says so in
  its log. `Make my hands.cmd` and `Make 3D movies.cmd` write there (finished movies are still skipped).
  `Check setup.cmd` says where they are. **To keep your settings, hands and 3D movie data, copy
  `<game folder>\fahrenheit\state\global\ffxvr\`.** `install-mod.ps1 -Uninstall -Purge` no longer deletes a hand pack of
  yours that is still in the mod folder. An older FFX VR does not look in the new place: going back to 0.2.0-alpha.1,
  move `hands\<your pack>\` and `fmvdepth\` back into the mod folder yourself, with the game closed.
- **Fahrenheit's mod manager: Refresh before Play.** When `Install.cmd` refuses because the manager is open, it now also
  says: after the install, choose *Mods > Refresh Installed Mods* in the manager before you press Play (on Play it writes
  the load order from its own list and leaves out a mod it has not seen). `Check setup.cmd` and the READMEs say it too,
  and that `Play.cmd` starts the game exactly as the manager's Play does, plus the log collection.
- **"Never hide distant characters" and "Draw the whole scene" switch on and off safely while you play.** Their code
  patches were written byte by byte while the game could be running that very code; each is now one atomic write that
  leaves no thread in the middle of an instruction, on or off. Nothing else changes.

### For developers

- **Every place FFX VR patches outside Fahrenheit's hooks is documented** in `docs/native-patches.md` (23 changes, 29
  places: the address, the bytes before and after, when and from which thread, whether it is undone, the setting that
  turns it off, and what Fahrenheit and FFX-60fps hook nearby), linked from README ("For other mod authors") and
  `docs/exe-analysis.md`. They stay native (`docs/fahrenheit-1.0.md`, "Load order and hooks").
- **The cull patches' live write** (`src/native/ffxvr_codepatch.h`): one aligned 8-byte `lock cmpxchg8b` per site that
  writes the block's other bytes back, then `FlushInstructionCache`; refused (-5) where a site does not fit one block.
  No instruction starts inside the changed bytes before or after, so 0x82E378 is now `66 90` (one nop, not two) and
  0x663CC0 / 0x663A30 keep `push ebp; mov ebp, esp` and jump from +3 to a stub (`pop ebp; mov al,1; ret 4`) instead of
  `mov al,1; ret 4` over the entry. `tests/codepatch` (run by `tests/odsword/run.sh`) checks the helpers, the rule on the
  bytes, and the real patch code behind Windows stand-ins. No ABI change.
- **`ffxvr_native.pdb` ships** (Fahrenheit's distribution guide). The compiler maps the repository to `/_/`
  (`/pathmap`); `tools\build-mod.ps1` builds the native project through a drive letter of its own (`subst`, removed after
  the build), because MSVC's linker writes its working folder and command line into the pdb and cannot map them; no
  embedded manifest (it put a `%TEMP%` path into the pdb). `-Rebuild` rebuilds the native half; `package-release.ps1` uses
  it, reads the pdb stream by stream and refuses the user folder, any `\Users\` path and the repository's folder in it.
  What a pdb can still name: `docs/release.md`, "No personal paths".
- **The player's own data in Fahrenheit's state folder** (`src/managed/player_data.cs`, ABI 81: `ffxvr_data_dir`): own
  hand packs, FMV depth and `bone_labels.txt` in `<fahrenheit>\state\global\ffxvr\`, read there first and then in the mod
  folder; the developer captures (BMP, DDS, bone captures) go into the session's logs folder with the logs. The tools
  find the folders with `tools\paths.ps1` `Get-FfxvrPlayerDir` (cases in `selftest-paths.ps1`); why and how:
  `docs/design-notes.md`, "The native pdb ships, and the player's own data".
- `tools\build-fps60.ps1` already wrote `CFG-MENU=0`; its comment now names the real cause, which `docs/setup.md`
  ("Frame rate: the FFX-60fps mod") describes. `tools\paths.ps1` reads and sets the line as FFX-60fps reads it
  (`Get-FfxvrFps60CfgMenu`, `Set-FfxvrFps60CfgMenuOff`), with the same cases in `tools\selftest-paths.ps1` and
  `tests/pins.py`.

## 0.2.0-alpha.1 - 20 December 2026

FFX VR now runs on **Fahrenheit 1.0.0** (the official release) and **.NET 11**. It also brings
your own sword in Tidus's and Auron's overdrives, a fix for VR controllers that did nothing (GitHub #4), and easier
extras. It does not run on the older alpha releases of Fahrenheit, and 0.1.0-alpha.2 will not run on Fahrenheit 1.0:
**update both together**. 0.1.0-alpha.2 stays the last release for the alphas of Fahrenheit.

**Requires** FINAL FANTASY X/X-2 HD Remaster (Steam, after the 1 October 2026 patch), **Fahrenheit 1.0.0** (the official
release, `fahrenheit_release_windows_v1.0.0.zip`; a later 1.0.x also works), the **.NET 11 runtime** and the **Visual C++
Redistributable 14.52.37029 or later** (x86 required, x64 recommended; `Install.cmd` offers to install what is missing),
and a Quest 3 with Virtual Desktop's VDXR OpenXR runtime (SSW Disabled, the game's V-Sync off). Recommended on an RTX
3080 Ti class GPU: the game at 2560x1440, Virtual Desktop at 90 Hz and FFX-60fps at `fps=90`.

**Updating from 0.1.0-alpha.2 or older:** Fahrenheit has to be updated too. Your saves, settings and other mods are kept.

1. Close the game. Delete the folder `<game folder>\fahrenheit\bin`. Only `bin`.
2. Download `fahrenheit_release_windows_v1.0.0.zip` from Fahrenheit's releases page and extract it into
   `<game folder>\fahrenheit\`, so that its `bin` folder becomes `<game folder>\fahrenheit\bin`.
3. Extract the new FFX VR zip and double-click its `Install.cmd`. It offers to install what Fahrenheit 1.0 needs.
4. Double-click `Check setup.cmd` (no FAIL lines), then `Play.cmd`.

Your settings move by themselves at the first start (below). FFX VR 0.1 on Fahrenheit 1.0, or FFX VR 0.2 on the old
Fahrenheit, does not work.

### What's new for players

- **Your own sword in Swordplay and Bushido.** With F8 > Battle > Weapons > "Weapon in your hand" and "also in Swordplay
  and Bushido" on, Tidus's sword (with "Tidus: swing for Swordplay") and Auron's (with "strike the targets") stay in
  your right hand through the overdrive, held just as in the rest of the battle. You swing the real sword: a flick of
  the wrist counts for Tidus, and Auron's targets are cut by the blade itself, even on a very fast swing. The left hand
  keeps its glowing blade.
- **Auron's Bushido keeps the view live.** While you give Bushido's inputs the game shows a dimmed still picture of the
  battle, which froze your sword in place. FFX VR now shows the live view there instead, still dimmed, so the sword in
  your hand moves. F8 > Overdrives > Bushido targets > "Keep the view live in Bushido" (on by default) turns it off.
- **Tidus's sword sits right in your hand.** Its built-in grip was a quarter turn off. A grip you tuned yourself is kept.
- **The VR controllers work when another game controller is plugged in** (GitHub #4). A PlayStation or Nintendo pad
  without Steam Input, vJoy, a SpaceMouse, a button box or pedals could make the game ignore the VR controllers. They
  are now put first while they are in use, and the game's own order comes back when they stop. To keep a real pad as
  the game's pad in the headset, untick F8 > Developer > Logging & status > Headset and controllers > "VR controllers
  first".
- **The keyboard and controllers no longer lock up with the F8 menu open in the headset** (GitHub #4). In the headset
  the menu only takes your input while you point at it.
- **The Steam Frame is confirmed working** (GitHub #1): a tester played on one over SteamVR. The Valve Index controllers
  are still untested, and SteamVR stays experimental. The menus and logs now say "the VR controllers" instead of "the
  Quest controllers".
- **Install.cmd offers what Fahrenheit 1.0 needs.** It checks for the .NET 11 runtime and the Visual C++ Redistributable
  (x86 and x64), lists what is missing, where it comes from (Microsoft, through winget) and the exact commands, and asks
  "Install them now? [y/N]". Only `y` installs anything. Without the x86 parts the mod cannot load, so it then installs
  nothing; the x64 parts are only for Fahrenheit's own launcher and mod manager, so without them it only warns. It
  stops at an older Fahrenheit with the update steps above, and it does not run while the game or Fahrenheit's mod
  manager is open. It never deletes or replaces Fahrenheit's files.
- **Your settings now live in Fahrenheit's own place for them**: `<game folder>\fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule`
  (a text file; Notepad opens it), no longer `mods\ffxvr\ffxvr.ini`. At the first start FFX VR moves your old settings
  there by itself and renames the old file to `ffxvr.ini.migrated`. Nothing else changes: F8 is still where you change
  settings. Edit the file by hand only with the game closed; to start again from the defaults, delete or rename it with
  the game closed. Installing, updating and uninstalling never touch it.
- **One folder per session for the logs.** FFX VR's logs now go into Fahrenheit's folder for each game session,
  `<game folder>\fahrenheit\logs\<session>\` (named after the date and time it started, in UTC), next to Fahrenheit's
  own logs. For a bug report, zip that folder: `Play.cmd` does it for you when the game closes and says where the zip is.
- **Check setup.cmd checks more:** the Fahrenheit version and where it is, the .NET 11 and Visual C++ parts, the mod's
  line in Fahrenheit's load order, whether all of the mod's start-up hooks went in in the last run, Fahrenheit's newest
  crash log, where your settings are, your game controllers (it warns about one the game may read instead of the VR
  controllers), your own hand packs and 3D movies, and the RivaTuner, Special K and administrator settings below.
- **RivaTuner, Special K, administrator.** Following Fahrenheit's compatibility guide: in RivaTuner (RTSS, also MSI
  Afterburner's overlay) turn on "Use Microsoft Detours API hooking", or F7, the save screen and F8 do not show; in
  Special K turn its crash handler (`UseCrashHandler`) off for the game; never run the game or Fahrenheit as
  administrator (`Check setup.cmd` now fails when Windows is set to).
- **F7 and F8.** F7 opens Fahrenheit's own settings screen (new in Fahrenheit 1.0; FFX-60fps uses F7 too). F8 is still
  FFX VR's menu.
- **Crash logs come from Fahrenheit.** Fahrenheit 1.0 writes `<game folder>\fahrenheit\crash\*.log` and `*.dmp`.
  `Play.cmd` copies that run's `.log` files (never a `.dmp`) for a bug report. They contain your Windows user name: look
  at a `.log` before you post it publicly, and send a `.dmp` only privately, when asked.
- **A second download for Fahrenheit's mod manager: `ffxvr.zip`.** The mod folder alone, for *Mods > Install Mod*. The
  manager only copies files and skips `Install.cmd`'s checks, so take the usual zip too for `Check setup.cmd` and
  `Play.cmd`. `Install.cmd` stays the tested way.
- **Easier extras:** `Make 3D movies.cmd` and `Make my hands.cmd`, double-click launchers next to `Install.cmd`. The 3D
  movie converter is now in the zip: it says what it needs (an NVIDIA GPU with 8 GB or more, Python, ffmpeg, about
  6.5 GB of disk and about 40 minutes), offers a quick preview, then makes the depth for the movies on your PC from your
  copy; tick F8 > Movies > "Movies in 3D" afterwards. For your own hands, drag a character model `.obj` you own onto
  `Make my hands.cmd`. Both results stay private: never share them. The zip's README explains each extra.

### For testers and developers

- `ffxvr.pdb` now ships with the mod and is installed next to `ffxvr.dll`, so Fahrenheit's crash reports are readable.
  It names no folder of the PC it was built on.
- FFX VR installs no crash handlers of its own any more: Fahrenheit's crash logs are the reports. The "last words"
  logging of 0.1.0-alpha.2 is now a developer option, off by default: F8 > Developer > Logging & status > "crash last
  words" (`diag_crash_lastwords`).
- A safety check at launch: before each of FFX VR's hooks goes in, the start of the game function is checked, and a
  hook that does not fit is skipped (its feature is off for the session) instead of stopping Fahrenheit's own hooks. A
  few seconds after launch the mod checks that all its hooks went in and names any that did not in `ffxvr_diag.log`, and
  in a red line in F8.
- `tools\set-logging.ps1` and `install-mod.ps1 -ResetLogging` work before and after the settings move, and keep one copy
  of the file as it was (`<file>.set-logging.bak`). A damaged settings file is kept as `FFXVR.FFXVRModule.bad` and the
  defaults are used.
- `install-mod.ps1 -InstallPrereqs` installs the missing parts without asking; `Install.cmd -NonInteractive` never asks
  and never waits for a key, and `Install.cmd` returns the installer's exit code.
- Fahrenheit kept outside the game folder can be named with `FFXVR_FH_DIR` or `$FfxvrFhOverride` in
  `tools\paths.local.ps1` (untested; `<game folder>\fahrenheit\` stays the tested place).
- Building needs the .NET 11 SDK (`winget install Microsoft.DotNet.SDK.11`).
- New lines in `ffxvr_diag.log` for controller problems (`input:`, `xipad:`, `imgui:`); F8 > Developer > Logging &
  status > Headset and controllers names the device the game reads.
- F8 > Developer > Weapons > "Swordplay and Bushido hits are measured on the real sword" (`weapon_hands_od_sword`, on by
  default) replaces the old `weapon_hands_od_tip`.
- The 3D movie converter's model weights are downloaded from a fixed revision and checked against a pinned SHA-256.
- Not done yet: six guarded memory reads in the native DLL that Fahrenheit's guide also asks mods not to use, and
  shipping `ffxvr_native.pdb` (`docs/fahrenheit-1.0.md`, "Deferred").

### Known issues

- **FFX-60fps** is optional. If the game closes at startup with FFX-60fps installed, a tester (issue #3) found that
  FFX-60fps **pre-release 0.4 (17 October 2026)** works with FFX VR; the developer's own build, from 18 October 2026, is
  close to it. Newer FFX-60fps releases have made the game close at startup for some testers. Use pre-release 0.4 for
  now, or play without FFX-60fps. We are looking into it.
- **Tried so far, on the developer's setup only** (Quest 3, Virtual Desktop, RTX 3080 Ti, Windows PowerShell 5.1):
  `Check setup.cmd` with no FAIL; all of the mod's start-up hooks in; about 90 fps in the headset; Tidus's, Lulu's and
  Auron's overdrives with the sword in hand; the logs in the session folder; the settings moved from `ffxvr.ini`.
- **Not tried yet with this release:** Fahrenheit's intro; F7, flat and in the headset; the save screen and loading an
  old save; `import-steam-saves.ps1`; movies, flat and in 3D; blitzball; the VR controllers at startup without a PC
  controller; the GitHub #4 fix after opening F8; `Make my hands.cmd` and `Make 3D movies.cmd`; installing from the
  release zip; `Install.cmd` with Fahrenheit's mod manager open; installing the x86 .NET runtime through `Install.cmd`
  when the .NET SDK is already there; `ffxvr.zip` through the mod manager. Reports welcome.
- Fahrenheit can write a crash log, and hold the game for up to a minute, for an error that did not crash the game.
- SteamVR beyond the Steam Frame is untested (the Valve Index controllers among it).
- Each character's weapon grip is a first guess; some weapons may sit oddly in your hand.
- Stick turning can still show some ghosting at 120 Hz with `fps=60` (none at 90 Hz with `fps=90`).
- The other known issues of 0.1.0-alpha.2 still apply (the sphere grab in Djose only, spells seen from where you stand,
  blitzball on a stereo screen, the HD texture pack's cost).

## 0.1.0-alpha.2 - 12 December 2026

For the testers of 0.1.0-alpha.1: an easier install, a setup check, SteamVR controller bindings, and everything since.

**Requires** the same as 0.1.0-alpha.1: FINAL FANTASY X/X-2 HD Remaster (Steam, after the 1 October 2026 patch),
Fahrenheit v1.0.0-alpha12 (the official release), the .NET 10 x86 runtime, and a Quest 3 with Virtual Desktop's VDXR
OpenXR runtime (SSW Disabled, the game's V-Sync off). Recommended on an RTX 3080 Ti class GPU: **the game at 2560x1440,
Virtual Desktop at 90 Hz and FFX-60fps at `fps=90`**, with the mod's anti-aliasing at 4x (120 Hz with `fps=60` also works).

**Updating from 0.1.0-alpha.1:** extract the new zip and double-click its `Install.cmd`. Your `ffxvr.ini` is kept, and
no default of an existing setting changed in this release, so nothing needs ticking; the new settings below start at
their defaults (weapons in your hands and the overdrive bar's new look are on; the faster grab is off until you turn it
up).

### Easier to install, and a setup check

- **Double-click to install and play** (GitHub #2): the zip now has `Install.cmd`, `Play.cmd` and `Check setup.cmd` at
  its top. Extract the zip, double-click `Install.cmd`, read what it says, then double-click `Play.cmd`. The windows stay
  open at the end so you can read them. (Double-clicking a `.ps1` file opens it in Notepad: use the `.cmd` files.) The
  PowerShell commands still work as before. The files are not code-signed: unblock the zip before extracting it
  (right-click > Properties > Unblock), or answer Windows' "Windows protected your PC" with More info > Run anyway.
- **`Check setup.cmd`** looks for the setup problems testers ran into and prints a PASS / WARN / FAIL list with a one-line
  fix for each, then saves it to `logs\setup-check-*.txt` for a bug report. It changes nothing. It checks: not running
  as administrator; where the zip was extracted; the game folder and its Steam build; Fahrenheit in
  `<game folder>\fahrenheit\bin\` (and names the usual mistakes: a `fahrenheit_release_...` folder in between, a `bin`
  folder straight in the game folder, Fahrenheit's files without `bin`) and its version; the .NET 10 x86 runtime (in
  Program Files (x86), DOTNET_ROOT or its registered location); the
  32-bit OpenXR runtime and any implicit OpenXR layers; the installed mod, its version against the zip's, the load order
  and diagnostics left on; FFX-60fps (see below), `fps=` and the headset rate it suits; the game's V-Sync and resolution;
  whether the Virtual Desktop Streamer runs; and how the last game run ended.
- **The installer stops when the mod could not load** (GitHub #3): without Fahrenheit or the .NET 10 x86 runtime it now
  installs nothing and prints the fix (before, it installed and said a check needed fixing); `install-mod.ps1 -Force`
  from PowerShell installs anyway. It ends with the setup check's list.
- **The README leads with the double-click route**, shows the right Fahrenheit folder layout
  (`<game folder>\fahrenheit\bin\fhstage0.exe`), and says the `mods` folder appears only when the installer makes it.

### FFX-60fps: which build was tested

FFX VR was tested with an FFX-60fps build from 18 October 2026 (the developer's own); no public FFX-60fps release has
been tested with it. Newer releases turn on many more of its features, and two testers' game closed at a white window
right after starting with one at `fps=90` (GitHub #1, #3). **If the game closes at a white window at startup, try without
FFX-60fps first** (move `fps60_ffx.dll` and `dbghelp.dll` out of the game folder). `Check setup.cmd` lists the FFX-60fps
it finds and reports that crash when the last run's log shows it.

### SteamVR (experimental)

- **Steam Frame and Valve Index controller bindings** (GitHub #1): on SteamVR the mod used to offer only a Quest Touch
  binding, which SteamVR remapped to the Steam Frame without its left stick and left buttons. It now has its own bindings
  for the Steam Frame (when SteamVR offers them) and the Valve Index controllers, laid out like the Quest's: on the Frame
  the left d-pad's down is X and its up, left and right are Y, the right A is A and the right B, X and Y are B (Valve's
  own layout for Quest games), and the View button is the left menu button; on the Index each hand's A / B are A / B
  (right) and X / Y (left), and a firm press of the left trackpad is the left menu button (README, Controls). **New and
  untested; testers welcome.** Other controllers keep SteamVR's remapping of the Quest layout, menu included. Quest +
  Virtual Desktop (VDXR) stays the tested setup, and nothing changes there. The log now says which binding SteamVR chose
  (`xr: interaction profile now: ...` in `ffxvr_diag.log`).

### In the game (since 0.1.0-alpha.1)

- **The Quest controllers work at startup without a PC controller** (fixed): sometimes they did nothing after the game
  started until a PC controller had been switched on once. With no controller attached, the mod now gives the game a pad
  of its own for the Quest controllers as soon as they are live (`xipad:` lines in `ffxvr_diag.log`; F8 > Developer >
  Logging & status > Headset and controllers, "game pad slot 0").
- **The F8 menu fits the headset panel**: its rows wrap instead of running off the right edge, a wide table scrolls
  sideways, the scrollbars are wide enough for the laser pointer, and the panel is a little wider.
- **Weapons in your hands in first-person battles** (F8 > Battle > Weapons, on by default): the character you look
  through holds his own weapon in your right controller, at its true size, and his armour piece in your left, while he
  stands in place; the game's animation takes them back for attacks, skills and overdrives and they return after. With
  Tidus's swing for Swordplay or Auron's strike the targets on, the sword stays in your hand through the overdrive's input
  window. Each character's grip is a first guess for now.
- **The overdrive bar in front of you**: Tidus's Swordplay bar (with "Tidus: swing for Swordplay" on) and a countdown for
  Lulu's Fury (with "Lulu: circles for Fury", on by default) sit straight out in front of you on their own layer, never under the menu panel, and the game's own
  Swordplay bar and Fury window are hidden while they show (F8 > Overdrives; "above your hand" is the old place). With the
  optional art zip (`ffxvr-target-art-<version>.zip`, AI-generated) they are drawn as ornate bars; without it as plain
  ones. **Lulu's Fury count** ("x5", the spells Fury will cast) sits at the countdown's end.
- **The plain overdrive visuals show in the headset**: the plain Swordplay bar, the light blade and its trails and Lulu's
  spin dots were never drawn in the headset, and her ring showed from one side only. Fixed.
- **Faster grab across the map** (F8 > Controls > Grab the world): "pan speed" and "faster when pulled quickly" for the
  grab in the seat view and the diorama, so a pull covers more ground. Off (the old 1:1 pull) until you turn them up.
- **Third person keeps everyone shown during spells**: characters the game's battle camera hides for a moment during some
  actions (Thundara, Pray) no longer vanish in third person, as already in first person and the diorama.
- **The 2560x1440 startup crash on a 4K desktop is fixed** (res-fix): the game's own Esc menu overran a buffer when the
  display did not list the game's resolution and closed the game at the title. The mod patches that at launch, so the
  desktop can stay at 4K and no custom resolution is needed (if it still crashes at the title, the custom resolution is
  the fallback: README, section 6).
- **`tools\desktop-res.ps1` and `run-ffx.ps1 -Desktop 2560x1440`**: list your display's sizes, and switch the desktop to
  one for a run and back when the game closes.
- **`tools\game-settings.ps1`**: `-Profile vr -Fps 90` also sets FFX-60fps's `fps=`; the game's window mode is chosen to
  suit the size (borderless for a size other than the desktop's; fullscreen only for a size the display lists); a size the
  display does not list is allowed (with the note that it relies on the mod's fix); `-Desktop` checks against the size
  run-ffx will set.
- **Better crash logs at the headset start**: the mod writes its last words before a crash at the headset's start, and
  the game's resolution and screen mode, to `ffxvr_diag.log`.

Developer-only: GPU phase timers on the `perf:` line and an "eye 2 off for 5 s" measurement (F8 > Developer).

### Known issues

- SteamVR (Steam Frame, Valve Index) is experimental: the new bindings have not been tried on SteamVR yet. Please report
  how they work.
  - (Since then, the Steam Frame has been confirmed working by a tester; the Valve Index is still untested. See
    0.2.0-alpha.1.)
- Newer FFX-60fps builds than the one tested can crash the game at startup (above).
- Each character's weapon grip is a first guess; some weapons may sit oddly in your hand.
- Stick turning can still show some ghosting at 120 Hz with `fps=60` (none at 90 Hz with `fps=90`).
- The other known issues of 0.1.0-alpha.1 still apply (the sphere grab in Djose only, spells seen from where you stand,
  blitzball on a stereo screen, the HD texture pack's cost), except "weapons are not in your hands yet".

## 0.1.0-alpha.1 - 17 November 2026

The first public release.

**Requires** FINAL FANTASY X/X-2 HD Remaster (Steam, after the 1 October 2026 patch), Fahrenheit
v1.0.0-alpha12 (the official release), the .NET 10 x86 runtime, and a Quest 3 with Virtual Desktop's
VDXR OpenXR runtime (120 Hz or 72 Hz, SSW Disabled, the game's V-Sync off). FFX-60fps at 60 fps is
recommended. The Re-Remastered HD texture pack is optional and **not recommended without hardware stronger than an
RTX 3080 Ti**: it caused performance problems on the developer's PC, and it needs a lot of disk space (the Medium pack
is about 18 GB of loose files once installed).

**Updating from a test build:** your `ffxvr.ini` is kept, so the new defaults below do not reach you by themselves. VR
hands were off by default before this release: tick F8 > Hands > "VR hands: your own hands at the controllers" to get
them (the cloister sphere grab and tap to press need them). The other defaults that changed: Auron's Bushido on
"strike the targets" with the targets at 0.76 m, size 1.6 and "More time for Bushido (x)" 2 (F8 > Overdrives), the
battle start effect "head-locked" (F8 > Battle), and `hd_cluster_cache` on. Or delete `ffxvr.ini` with the game closed
to start from the defaults.

### What's in it

- **Stereo 3D in the headset** for the field, battles and in-engine cutscenes, with head tracking and
  the headset's own field of view.
- **Three views**, switched with right grip + right stick click: **first person** (your own body
  hidden, your shadow kept), **third person** behind the player, and a **tabletop diorama** you can
  grab, move and scale with the grips. In battle, first person follows whoever is on the field and the
  summoner during a summon; left grip + right stick click cycles through the party.
- **A steady view during scripted moves** (F8 > View > First person > "Steady view during scripted moves", on by
  default): in first person, when the game moves your character by itself at an interaction (taking a cloister sphere,
  for one), your eyes stay where you stood instead of being pulled along.
- **Battles show everyone who should be there.** In first person only your own character is hidden (F8 > View > First
  person > "Your body in battle": "hide by model (only your own character)"), so an aeon or a party member who comes
  close stays visible. Characters the game's battle camera would hide for a moment during some actions stay shown in
  first person and the diorama (F8 > Battle > "Characters the game's battle camera hides": "keep them shown"). Spells
  that draw a character by themselves (Holy, and probably others) now show the target and their effects in the 3D view
  with the battle menus on their panel (F8 > Battle > "Characters a spell draws by itself": "in 3D"). "Aim spell
  effects at your eyes" is there to try (experimental, off by default).
- **The battle diorama is a table centred on the fight**: the party members on the field and the enemies, not the
  members on the bench (F8 > Battle > "Battle diorama: centre on the fight"). It starts each battle from the default
  view, looking from the party toward the enemies ("Battle diorama: start each battle from the default view"), holds
  still while characters run in to attack, and puts the field's own diorama view back when the battle ends.
- **A UI panel** for menus, dialogue and the battle command window, which comes closer when the scene
  does and has a soft backing behind the text.
- **A virtual screen** for 2D scenes, pre-rendered movies and Fahrenheit's save screen; a **stereo 3D
  screen** with automatic depth for blitzball (optionally for the whole game).
- **The game's own battle cursors in 3D** over their targets.
- **The battle-entry glass break** shown in the headset, locked to your head by default (F8 > Battle > "Battle
  start effect:": "head-locked"; "frozen world" and "original" are the other choices).
- **Quest controllers as the gamepad**, with the game's rumble on the controllers. They also work in Fahrenheit's
  save / load screen; the left stick acts as a gamepad's in battle and menus (it follows your view only while you walk);
  in battle and the diorama a quick squeeze of a grip is LB / RB (switch characters, scroll the turn order) while a held
  grip still grabs. The triggers need about 12 % of their travel to press (XInput's standard threshold), so a finger resting
  on one presses nothing.
- **Smooth stick turning at the headset's refresh rate** (stick reprojection), and the last picture
  kept, head-tracked, while the game loads instead of a black headset.
- **Faster loads in the headset**: the game's loader no longer waits while the mod waits for the headset's next frame,
  and the textures of the field and battle maps stay loaded across random battles in one zone (`hd_cluster_cache`, on
  by default; its switch is in the Developer tab).
- **4x MSAA** handled by the mod; the F8 overlay warns when the game renders below the headset's
  resolution.
- **The F8 overlay** for every setting, saved to `ffxvr.ini` (hand edits are read back while the game
  runs): a header with the headset switch, Recentre, the status and the version, then tabs (View, Controls, Battle,
  Overdrives, Movies, Hands). Every tooltip names its ini key; experimental settings are marked, and a setting that needs
  the next launch says so. The **Developer** checkbox (`diag_verbose`, off by default) adds the Developer tab and the
  verbose log; the engine-lock option for loads (`load_lock_release`) is there now, not on a player tab.
  In the headset the F8 menu is **a panel fixed in the room**, about 1 m ahead and a little below your eyes, sharp
  enough to read: squeeze a grip on it (pointing at it or touching it) to move it, both grips to resize it; it opens where
  you left it, and Home or **Bring here** puts it in front of you again. Point at it with either controller: a beam and a
  dot show where, the trigger clicks, the stick scrolls, and neither reaches the game meanwhile.
  Hold the left grip and press the left menu button to open or close the menu, as F8 does (the button alone is still
  Start; Virtual Desktop keeps that button's long press and double tap for its own menu).
- **Installer** (`tools\install-mod.ps1`) that checks every requirement, and `tools\run-ffx.ps1` that
  starts the game and collects the logs for a bug report.
- **VR hands, on by default**: your hands drawn at the controllers in first
  person (optionally in the diorama, third person and the seat view; never in battle), depth-tested in both eyes,
  fingers following the trigger, grip and touch sensors. A fresh install shows our generic dark glove; F8 > Hands >
  **hand model** picks the look: that glove or our generic bare hand (MIT), or a pack
  you make from a model you own with `tools\import-hands.ps1` (Python 3 + numpy). Such a pack is marked private and
  stays on your PC; the mod's tools never package, copy or delete it. With VR hands on, **tap to press action**: squeeze
  the grip and push your hand forward about a hand's width toward what you face to press confirm (talk, examine, open) in
  the field in first person; never in battle, menus, the sphere grid or the save screen, nor (unless you tick it) while a
  text box is up.
- **Cloister of Trials spheres with your hands (Djose only so far)**, in first person with VR hands (F8 > Hands >
  "Grab spheres with your hands (Cloisters of Trials)"): a label names the sphere or socket your hand comes near
  ("Take ...", "Insert ..."; "Step closer" when you are not near enough), and a squeeze of that hand's grip takes or
  places the sphere, the game's prompt answered for you (in English; in another language the grip presses A once and
  the prompt shows as usual). The sphere you carry is drawn in your palm ("Carried sphere in your hand", "Sphere
  straight to and from your hand"), and the game's take / place animation passes quickly ("Fast sphere grab", with a
  speed slider). The Destruction Sphere and the other cloisters still use the A button.
- **Overdrives with gestures** (F8 > Overdrives; the buttons always keep working): Lulu's Fury by drawing circles, and
  for Auron's Bushido cut each input's target along its arrow with a blade in either hand ("strike the targets", on
  by default; the targets sit 0.76 m ahead at 1.6 times size, with twice the game's time). "Practice targets" lets you try them without a battle, "More time for Bushido"
  slows the game's timer, and "Overdrives always ready" lets you practise any overdrive at once. An optional download,
  `ffxvr-target-art-<version>.zip` (AI-generated art), turns the targets into textured medallions. "Tidus: swing for
  Swordplay" and Bushido's "slashes and punches" are there to try (off by default).
- **3D damage numbers** (F8 > Battle, experimental, off by default): the damage and heal numbers at each target in the
  world.
- **Controller diagrams**: every button and every chord on two pictures, `docs/img/controls.png` and
  `docs/img/controls-chords.png` (also in the zip).
- **Chocobo rides in first person**: your eyes on Tidus's head on the bird, the bird's running bob smoothed
  (F8 > View > First person > Riding), the bird drawn under you (or hidden, if its neck is in the way);
  third person and the diorama follow the bird too.
- **Small logs by default**: one `ffxvr_diag.log` per session, at most 4 MB; the diagnostics for bug
  hunting are off; `tools\set-logging.ps1 -Profile Verbose` turns on a fuller log for a bug report, and
  `-Profile Release` turns it off again.

Developer-only: the research logs for work in progress (spheres, weapons, battle commands) are under F8 > Developer >
Inspect, off by default; a player never needs them unless asked.

### Known issues

- Stick turning can still show some ghosting (head turning is clean).
- The heat haze over fire is off in the headset (it was wrong in one eye).
- The dream-sequence filter is hidden in the headset; barely tested.
- The sphere grab works in Djose's cloister only; the Destruction Sphere there, and every other cloister, use the A
  button as in the flat game. The prompts are answered automatically only when the game runs in English.
- Weapons are not in your hands yet: in a first-person battle your character's weapon is where the game draws it, and
  the VR hands are not shown in battle.
- Spells and overdrives with their own staging are seen from where you stand, not from the game's camera, so some
  effects are seen from the side or from behind. Holy is the only spell looked at so far with "Characters a spell draws
  by itself:" on "in 3D"; if another spell, overdrive or aeon attack looks wrong, pick "on the menu panel, as before"
  and send the log.
- Blitzball uses a stereo screen, not a full VR view. Pre-rendered movies are flat by default.
- The Re-Remastered HD texture pack caused performance problems on the developer's RTX 3080 Ti and needs a lot of
  disk space: not recommended without stronger hardware.
- Only Virtual Desktop (VDXR) on a Quest 3 has been tested; SteamVR is not supported.
