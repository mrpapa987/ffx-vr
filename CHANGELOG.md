# Changelog

All notable changes for players. Versions follow [Semantic Versioning](https://semver.org/); the
`-alpha.N` releases are tested on one setup only (Quest 3, Virtual Desktop VDXR, RTX 3080 Ti).

## 0.2.0-alpha.1 - unreleased

Moves FFX VR to **Fahrenheit 1.0.0** and **.NET 11**. It also brings the sword swings in Swordplay and Bushido, the easier
extras and the controller fixes of GitHub #4. (Those were written for a 0.1.0-alpha.3, which was never released: they
first ship here.) It does not run on the older alpha releases of Fahrenheit; 0.1.0-alpha.2 stays the last release for those.

**Requires** FINAL FANTASY X/X-2 HD Remaster (Steam, after the 1 October 2026 patch), **Fahrenheit 1.0.0** (the official
release, `fahrenheit_release_windows_v1.0.0.zip`; a later 1.0.x also works), the **.NET 11 runtime** and the **Visual C++
Redistributable 14.52.37029 or later** (x86 required, x64 recommended; `Install.cmd` offers to install what is missing),
and a Quest 3 with Virtual Desktop's VDXR OpenXR runtime (SSW Disabled, the game's V-Sync off). Recommended on an RTX
3080 Ti class GPU: the game at 2560x1440, Virtual Desktop at 90 Hz and FFX-60fps at `fps=90`.

**Updating from 0.1.0-alpha.2 or older:** Fahrenheit has to be updated too. Your saves, settings and mods are kept.

1. Close the game. Delete the folder `<game folder>\fahrenheit\bin`. Only `bin`.
2. Download `fahrenheit_release_windows_v1.0.0.zip` from Fahrenheit's releases page and extract it into
   `<game folder>\fahrenheit\`, so that its `bin` folder becomes `<game folder>\fahrenheit\bin`.
3. Extract the new FFX VR zip and double-click its `Install.cmd`. It offers to install what Fahrenheit 1.0 needs.
4. Double-click `Check setup.cmd` (no FAIL lines), then `Play.cmd`.

Your settings are kept: at its first start FFX VR moves them out of `ffxvr.ini` into Fahrenheit's own place for them
(below, "Settings").

### Fahrenheit 1.0.0

- Built against Fahrenheit 1.0.0 (`Fahrenheit.Sdk` 1.0.0, commit 4892fc6). Building the mod needs the .NET 11 SDK
  (`winget install Microsoft.DotNet.SDK.11`); `tools\build-mod.ps1` says so when it is missing.
- The build tools only deploy or pack a build for .NET 11, never an older one left in `bin\`, and never the NuGet
  packages that Fahrenheit's SDK now writes on every build.
- **`Install.cmd` checks what Fahrenheit 1.0 needs and offers to install it.** That is the .NET 11 runtime and the Visual
  C++ Redistributable (14.52.37029 or later), each in x86 and x64. Everything missing is listed in one question: what it
  is, that it comes from Microsoft through winget (the Windows package manager), each exact command, and that Windows may
  show a UAC prompt. Then it asks "Install them now? [y/N]". Only `y` installs. Enter or `n` installs nothing: the
  commands are in the list above the question, and when a required (x86) part is missing it also prints that part's
  download page. After a `y` it checks again. winget's own messages are shown, then its exit code. If winget cannot
  start, ends with an error or leaves a part missing, the install goes on with the other parts, and one line names what
  is still missing and its download page. Without winget it gives the download pages. For scripts,
  `install-mod.ps1 -InstallPrereqs` is the yes: it installs the missing parts without asking (`-InstallDotNet` still
  works). Without it, and with no console to ask in (the input redirected, `Install.cmd -NonInteractive`, or PowerShell
  started with `-NonInteractive`), it never asks and never installs. `Install.cmd -NonInteractive` also does not wait for
  a key at the end, and `Install.cmd` now returns the installer's exit code (0: installed).
- **x86 is required, x64 is recommended.** The game is 32-bit, so without the x86 parts the mod cannot load, and
  `Install.cmd` installs nothing until they are there. The x64 parts are only for Fahrenheit's own launcher and mod
  manager: without them `Install.cmd` only warns.
- **`Install.cmd` stops at an older Fahrenheit** (an alpha) and prints the update steps above; `-Force` does not
  override that, as the mod cannot load into one. It never deletes or replaces Fahrenheit's files itself. Without any
  Fahrenheit it names the zip to download and where to extract it.
- **`Install.cmd` does not run while the game or Fahrenheit's mod manager is open.** The manager writes the load order
  again when you press Play in it, from the list it read when it started, and would drop a mod installed meanwhile.
- `Install.cmd` makes `mods\loadorder` when Fahrenheit's zip brought none (1.0.0's does not). It keeps every other
  mod's line as it is (also a name with letters that are not English), does not add `ffxvr` a second time when its line
  has a space after it, and removes blank lines (Fahrenheit does not start with one in the file).
- **`Play.cmd` copies Fahrenheit's crash logs of that run** into the run's log folder and says so. Fahrenheit 1.0 writes
  `<game folder>\fahrenheit\crash\*.log` and `*.dmp` when the game crashes, and also for an error that the game or a
  driver went on to handle, so **one can appear without a crash**; the game can look frozen for up to a minute while it
  is written. **They contain your Windows user name** (in folder paths): look at a `.log` before you post it publicly.
  `Play.cmd` never copies a `.dmp`: send one only privately, when asked.
- `Play.cmd` gives Fahrenheit the game's full path, so it also works with Fahrenheit in a folder of its own.
- **`Check setup.cmd`** now shows where Fahrenheit is and its version (1.0.x passes, an alpha is a FAIL with the update
  steps, 1.1 or later is a WARN); the .NET 11 runtime and the Visual C++ Redistributable (x86 missing: FAIL; x64
  missing: WARN); a WARN when Fahrenheit's mod manager is open; a FAIL when the `ffxvr` line in `mods\loadorder` is
  missing or not exactly `ffxvr`, or the file has a blank line (`Install.cmd` puts both right); a FAIL when the newest
  Fahrenheit log or FFX VR's shows a
  hook that could not be installed (it says that this is from the last run's log; at the end of `Install.cmd` it is
  only a WARN, as a new run has to clear it); the newest crash log (its name and time); and a note when RivaTuner (RTSS)
  or Special K is running (they hook the same Direct3D calls: if you have problems, close it and try again).
- **F7 and F8.** F7 opens Fahrenheit's own settings screen (new in Fahrenheit 1.0; FFX-60fps uses F7 too). F8 is still
  FFX VR's menu.
- **Fahrenheit's mod manager** (new in Fahrenheit 1.0) is not needed. It can install FFX VR too (*Mods > Install Mod*,
  then pick `mod\ffxvr\ffxvr.manifest.json`), but that is not the tested way. Close it before you run `Install.cmd`,
  and start VR with `Play.cmd`, which collects the logs.
- **Fahrenheit in another folder.** `<game folder>\fahrenheit\` stays the default and the only tested place. A
  Fahrenheit kept elsewhere can be named with `FFXVR_FH_DIR` or `$FfxvrFhOverride` in `tools\paths.local.ps1`; every
  tool then uses it, and stops with a message if `bin\fhstage0.exe` is not there.

### Fahrenheit's rules for mod authors

FFX VR now follows what Fahrenheit 1.0's guides ask of a mod (error reporting, distribution, compatibility).

- **`ffxvr.pdb` ships with the mod** and is installed next to `ffxvr.dll` (Fahrenheit's guides: it is what makes a crash
  readable). It holds no folder of the PC it was built on: the build maps the source folder to a neutral one, and the
  packaging stops if the pdb or a DLL names a user folder.
- **No crash handlers of the mod's own in a player's install.** Fahrenheit asks mods not to install exception handlers or
  report errors their own way: its crash logs and dumps (`<game folder>\fahrenheit\crash\`) are the reports. The "last
  words" FFX VR wrote at a crash (0.1.0-alpha.2's headset-start crash logging) are now a developer option, off by default:
  F8 > Developer > Logging & status > "crash last words" (`diag_crash_lastwords`, at the next launch).
  `tools\set-logging.ps1 -Profile Release` turns it off.
- **FFX VR's logs are in Fahrenheit's logs folder for the session.** Fahrenheit 1.0 gives every game session a folder of
  its own, `<game folder>\fahrenheit\logs\<date>_<time>\` (the session's start, in UTC), with its own logs and one per
  mod. `ffxvr_diag.log`, `ffxvr_native.log` and FFX VR's other logs now go there too, instead of the mod folder, so one
  zip of that folder is the whole bug report. `ffxvr_diag.prev.log` is gone (every session keeps its own folder). Only
  when that folder cannot be found does the mod write into its own folder, as before, and the log's first line says so.
  Pictures and other captures stay in the mod folder.
- **Settings: in Fahrenheit's state folder, no longer in `ffxvr.ini`.** Fahrenheit 1.0 asks mods to keep their data in
  its "global state" file for the mod instead of files of their own. FFX VR's settings now live in
  `<game folder>\fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule` (a text file without an extension). Nothing else
  changes: F8 is still the one place to change them, they are saved at the same moments, and the text inside is the same
  `key=value` text as `ffxvr.ini`, under a `[settings]` line.
  - **Your tuning is kept.** At the first start of this version, FFX VR copies your `ffxvr.ini` into that file once, then
    renames the old file to `ffxvr.ini.migrated` (it is never deleted, and never read again). One line in FFX VR's
    module log and in `ffxvr_diag.log` says so. If both have settings later, the state file wins and `ffxvr.ini` is
    ignored. `Check setup.cmd` says where your settings are and whether they were moved.
  - **Editing by hand:** only with the game closed (the game holds the file open while it runs). Notepad opens it.
  - **Starting again from the defaults:** with the game closed, delete or rename that file. `Install.cmd` and
    `install-mod.ps1 -Uninstall` (also with `-Purge`) never create, change or delete it, so an update or a reinstall
    keeps your settings. `-Purge` also keeps an old `ffxvr.ini` the mod has not moved yet.
  - A damaged settings file (after a power cut, say) is kept as `FFXVR.FFXVRModule.bad` next to it, and the defaults
    are used. The `ffxvr.ini.bak` copies are not made any more; old ones can be deleted.
  - `tools\set-logging.ps1` and `install-mod.ps1 -ResetLogging` work before and after the move: they change whichever
    file the mod will read at its next start, with the game closed, and keep one copy of it as it was next to it
    (`<file>.set-logging.bak`, replaced at each run).
  - Fahrenheit's F7 settings screen is not used for FFX VR's settings yet: a mod cannot change or save a value there.
    Questions for Fahrenheit's developers are in `docs/fahrenheit-1.0.md`.
- **RivaTuner, Special K, administrator** (Fahrenheit's compatibility guide): `Check setup.cmd`, the README and the zip's
  README now give the settings Fahrenheit needs. RivaTuner (RTSS): turn on "Use Microsoft Detours API hooking"
  (*Setup > General > Compatibility properties*), or Fahrenheit's screens (F7, save and load) and F8 do not show.
  Special K: turn its crash handler (`UseCrashHandler`) off for the game; crash logs without a crash can still appear
  while it runs. `Check setup.cmd` now also fails when Windows is set to run `FFX.exe` or Fahrenheit's `fhstage0.exe` as
  administrator (*Properties > Compatibility*), which Fahrenheit does not support.
- **`ffxvr.zip` for Fahrenheit's mod manager**, a second download next to the usual zip: the mod folder alone, in the
  layout the manager installs (*Mods > Install Mod*). The manager only copies files: it skips `Install.cmd`'s checks
  (.NET 11 and Visual C++, the Fahrenheit version, the OpenXR runtime) and the tools are not in it, so take the usual
  zip too for `Check setup.cmd` and `Play.cmd`. `Install.cmd` stays the tested way.
- **`Play.cmd` zips that folder for you** when the game closes (`logs\run-<date>-<time>-fahrenheit-logs-<session>.zip`)
  and names it; `Check setup.cmd` names the newest session in which FFX VR ran and reads FFX VR's logs there.
- **Not done yet** (`docs/fahrenheit-1.0.md`, "Deferred"): the native DLL still guards six memory reads with
  exception blocks of its own (`__try`), which Fahrenheit's guide also asks mods not to use; they go in a later release.
  `ffxvr_native.pdb` is not shipped yet. `bone_labels.txt` (developer) and the mod's captures stay in the mod folder.

### Fixed

- **A hook that fails could stop Fahrenheit's own hooks.** Fahrenheit 1.0 starts its own runtime after the mods and stops
  installing hooks at the first one that fails, so a failed hook of FFX VR's could leave Fahrenheit's saves, file
  loading and even its overlay without theirs. Before each hook is set up at launch, FFX VR now checks the start of the
  game function: where the expected bytes are known and differ, or where the function is too short to hook, that hook is
  skipped, its feature is off for the session, and the log says which. A few seconds after launch it checks that every
  hook went in, and if one did not, it names it in `ffxvr_diag.log` and the FFX VR log (then look at Fahrenheit's
  `core.log` too). If the F8 window can still open, it also shows a red line.
- **The VR controllers did nothing when another game controller was registered on the PC** (GitHub #4), even one that is
  not a gamepad: a PlayStation or Nintendo pad without Steam Input, vJoy, a SpaceMouse, a button box or pedals. The game
  binds the controller it finds first and reads only that one, so the VR controllers came second and were ignored (the F8
  warning "not the game's first pad object"). Now the VR controllers are put first while they are live; the game's own
  order comes back when they stop for 3 s. To keep a real pad as the game's pad in the headset, untick F8 > Developer >
  Logging & status > Headset and controllers > "VR controllers first" (`vr_pad_first`, default 1). The same goes for an
  Xbox-style (XInput) pad attached at startup behind such a device: the VR controllers are merged into that pad, and it is
  put first while they are live.
- **The keyboard and the controllers locked while the headset's menu panel had the focus** (GitHub #4): ticking
  **Headset** in F8, or opening the panel, left the F8 window with the keyboard focus, and Fahrenheit then gives the game
  no input at all (keyboard, mouse and controllers) until F8 is closed. The panel now opens without taking the focus, the
  flat window's focus is dropped when the panel takes over, and in the headset the menu no longer holds the game's input
  while you are not pointing at it: when you point away, the menu also loses the focus, so the arrow keys and Enter move
  only the game and never change a setting in the menu (point at it and click to use it again). Typing into a text field
  and Fahrenheit's own screens work as before. Flat play is unchanged.
- `Check setup.cmd` lists the PC's game controllers (one line a device) and warns about each one that is not an
  Xbox-style (XInput) pad: the game may read it instead of the VR controllers. Wheels and flight controllers are listed as
  information only (the game ignores them), and disabled devices are left out. Information only, as before; it changes
  nothing.
- New lines in `ffxvr_diag.log` for such reports: the game's device list in its order (`input:`), the swap (`xipad:`),
  the game's pad slot 0 holding the main keyboard keys for over 2 s (`input:`), the game window not in front for over
  2 s in the headset (`input:`), and ImGui holding the game's input for over 2 s in the headset (`imgui:`). F8 >
  Developer > Logging & status > Headset and controllers names the device in the game's pad slot 0.

### Overdrives

- **Swing your own sword in Swordplay and Bushido** (with "Weapon in your hand" and "also in Swordplay and Bushido" on,
  F8 > Battle > Weapons): during Tidus's Swordplay (with "Tidus: swing for Swordplay" on) and Auron's Bushido (with
  "strike the targets") the sword stays in your right hand exactly as you hold it in the rest of the battle: its angle
  does not change when the bar or the targets appear. That sword is what counts, from the hand along its blade out to its
  tip: Tidus's swing is measured on the sword, so a flick of the wrist works as well as a swing of the arm (a slow turn to
  look at the sword, half a second or slower, does not count), and Auron's targets are cut by the blade (about 1.2 m), even
  on a very fast swing. The glowing blade of the right hand is not drawn; its trail follows the sword. The left hand
  keeps its glowing blade. F8 > Developer > Weapons > "Swordplay and Bushido hits are measured on the real sword"
  (`weapon_hands_od_sword`, on by default; it replaces the old developer option `weapon_hands_od_tip`): unticked, the
  sword is still in your hand, but Tidus's swing is measured at the hand and Auron's targets are cut by the old glowing
  blade's line, which is not drawn (only its faint trail). "Show the line the hits are measured on" beside it draws that line. The `odg:`
  (Swordplay), `odt:` (Bushido) and `wpnh:` lines in `ffxvr_diag.log` say what was used, and the `odt:` line is no longer
  cut short.
- **Auron's Bushido: the view stays live while you give the inputs, so the sword in your hand moves.** While Bushido's
  inputs are up the game shows a dimmed still picture of the battle instead of the live view; in the headset that froze
  the sword where it was when the picture was taken, and only the targets and the trail moved. The mod now puts the
  live view into that picture every frame (still dimmed by the game, in both eyes). F8 > Overdrives > Bushido targets >
  "Keep the view live in Bushido" (`od_bushido_live`, on by default) turns it off. It applies in a battle in the
  headset's 3D view with the overdrive gestures and Auron's on. Not yet tested in the headset. Each Bushido's `odt:`
  line in `ffxvr_diag.log` says in how many frames the still was replaced. With `diag_weapon` on, a Bushido also writes
  pictures of the window (`od_auron_b*_img_*.bmp`, in the mod folder) and two frame lists in `ffxvr_frame_auto.log` (in
  the session's logs folder).
- **Tidus's sword in your hand, the built-in grip:** it was a quarter turn off, so the sword did not lie along the fist
  until you tuned it in F8 > Developer > Weapons. A `weapon_grip_tidus` line that still holds the old built-in numbers
  is read as the new ones; a grip you tuned is kept.

### Easier extras

- **Easier extras: `Make 3D movies.cmd` and `Make my hands.cmd`** at the zip's root, double-click launchers like
  `Install.cmd`. **The 3D movie converter is now in the zip** (before, only the repository had it): `Make 3D movies.cmd`
  says what it needs (an NVIDIA GPU with 8 GB or more, Python 3.10 to 3.13, ffmpeg, about 6.5 GB of disk, about 40
  minutes), offers a quick preview first, makes the depth for the game's movies on your PC from your copy, and says to
  tick F8 > Movies > "Movies in 3D" (off by default). `Make my hands.cmd`: drag a character model `.obj` you own onto
  it (or double-click it and paste the path) to make your own VR hands; then F8 > Hands > hand model > rescan. Both
  results stay private: never share them.
- The zip's README lists the extras right after the quick start, and its section 6 gives each one a short "what it does /
  what you need / how / how to undo" block, with a new "3D movies" block. `Check setup.cmd` now lists the hand packs of
  your own and how many movies have depth (information only). TESTING.md has optional steps for both.
- The converter's model weights (Video-Depth-Anything-Small) are now downloaded from a fixed Hugging Face revision and
  checked against a SHA-256 pinned in the script; any other file is refused (before, the first download's hash was
  trusted and recorded).

### SteamVR

- **The Steam Frame is confirmed working** (GitHub #1): a tester ran FFX VR 0.1.0-alpha.2 (on Fahrenheit 1.0.0-alpha12)
  on a Steam Frame over SteamVR's OpenXR runtime (2.19.7), with no FFX-60fps and no PC controller. The Frame's own
  controller binding loaded with its touch sensors, and the controllers worked from the start. The Valve Index controllers are
  still untested, and SteamVR stays experimental beyond the Steam Frame. Quest + Virtual Desktop (VDXR) is still the main
  tested setup.
- The `xipad:` and `imgui pad:` lines in the log, the F8 status and F8 > Controls' checkbox now say "the VR controllers"
  instead of "the Quest controllers" (they work the same on a Steam Frame): "Use the VR controllers as the gamepad".

### Known issues

- Fahrenheit's F7 settings screen is untested in the headset: use it on the monitor.
- Fahrenheit can write a crash log, and hold the game for up to a minute, for an error that did not crash the game.
- Installing FFX VR through Fahrenheit's mod manager is untested: use `Install.cmd`.
- SteamVR beyond the Steam Frame, and FFX-60fps builds newer than the one tested: as in 0.1.0-alpha.2 (below).
- Each character's weapon grip is a first guess; some weapons may sit oddly in your hand.
- Stick turning can still show some ghosting at 120 Hz with `fps=60` (none at 90 Hz with `fps=90`).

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
