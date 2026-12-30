# FFX VR — alpha install guide

This guide is for building FFX VR from source with the scripts in `tools\`, which takes about
30–60 minutes the first time, mostly installing tools and waiting for builds. **Testers who just
want to play do not need it:** download the release zip from the
[Releases page](https://github.com/mrpapa987/ffx-vr/releases) and follow the `README.md` inside
(no build tools needed); [docs/tester-checklist.md](docs/tester-checklist.md) says what to try and
what to send back.

It has been developed and tested on one setup: Windows 11, an RTX 3080 Ti, and a **Quest 3
over Virtual Desktop (VDXR)**. Anything else is untested.

> An unofficial fan mod, not affiliated with Square Enix. You need your own copy of
> FINAL FANTASY X/X-2 HD Remaster on Steam. No game files are included.

---

## 1. What you need

### The game and the headset

| | Notes |
|---|---|
| **FINAL FANTASY X/X-2 HD Remaster** (Steam) | The current version, after the 1 October 2026 patch. Run it once normally before starting. |
| **A Quest headset + [Virtual Desktop](https://www.vrdesktop.net/)** | Virtual Desktop on the headset, and the **Virtual Desktop Streamer** on the PC. |
| **VDXR as the active OpenXR runtime** | In the Streamer app on the PC, choose **VDXR** as the OpenXR runtime. FFX is a **32-bit** program, so the 32-bit registration is the one that matters; the prerequisite check (step 3) shows it. SteamVR is experimental (a tester has confirmed the Steam Frame). |

### Build tools (all free)

| Tool | Why | Install (winget IDs as of Oct 2026; or use the official installers) |
|---|---|---|
| Git | Downloading the source | `winget install Git.Git` |
| PowerShell 7 (optional) | Not needed: every command below uses Windows PowerShell (`powershell`), which comes with Windows | `winget install Microsoft.PowerShell` |
| Visual Studio **Build Tools 2026** | Building the C++ part of the mod (and, optionally, Fahrenheit from source) | `winget install Microsoft.VisualStudio.BuildTools`, then in the Visual Studio Installer tick **Desktop development with C++**; **.NET desktop build tools** and the **vcpkg** component only for building Fahrenheit from source |
| vcpkg integration | Only for building Fahrenheit from source (step 4, optional) | After the Build Tools install, run once in a *Developer* prompt: `vcpkg integrate install` |
| .NET 11 SDK | Building the mod | `winget install Microsoft.DotNet.SDK.11` |
| .NET 11 runtime, **x86** (and x64) | Running the mod (it's 32-bit, like the game). The x64 one only for Fahrenheit's own launcher and mod manager | `winget install Microsoft.DotNet.Runtime.11 --architecture x86` (and the same with `x64`) |
| Visual C++ Redistributable 14.52.37029 or later, **x86** (and x64) | Fahrenheit needs it to start (1.1.0's own check asks for 37025; ours, 37029, covers 1.0.0 and 1.1.0). The x64 one only for its launcher and mod manager | `winget install Microsoft.VCRedist.2015+.x86` (and `Microsoft.VCRedist.2015+.x64`) |
| 7-Zip | Only if you install a texture pack (optional, and not recommended without hardware stronger than an RTX 3080 Ti: step 7) | `winget install 7zip.7zip` |

---

## 2. Get the source

Clone the repository anywhere you like. Nothing in the scripts assumes a particular folder:

```
git clone https://github.com/mrpapa987/ffx-vr.git
cd ffx-vr
```

**Run every command below from this folder**, in PowerShell, **not as administrator**.
Fahrenheit refuses to start when elevated.

---

## 3. Check your setup

```
powershell -ExecutionPolicy Bypass -File .\tools\check-prereqs.ps1
```

This writes `logs\prereqs.txt` and prints the same report. Look for:

- **.NET**: an 11.x SDK and an 11.x **x86** runtime.
- **Visual Studio C++ tools**: found.
- **OpenXR runtime → 32-bit**: a path ending in `virtualdesktop-openxr-32.dll`. If it says
  *none registered*, set VDXR as the runtime in the Virtual Desktop Streamer.
- **Paths the tools will use → game**: your FFX install folder.

### If the game folder isn't found

The scripts find the game through Steam, including extra Steam library folders. If yours is
somewhere unusual, tell them where it is in either of two ways:

- for this PowerShell window only:
  `$env:FFXVR_GAME_DIR = 'D:\Games\FINAL FANTASY FFX&FFX-2 HD Remaster'`
- permanently: create `tools\paths.local.ps1` (it's not in git) containing one line:
  `$FfxvrGameOverride = 'D:\Games\FINAL FANTASY FFX&FFX-2 HD Remaster'`

The folder you give must contain `FFX.exe`.

---

## 4. Install Fahrenheit (the mod loader)

FFX VR runs inside [Fahrenheit](https://github.com/fahrenheit-crew/fahrenheit). FFX VR 0.2.0 and later
need Fahrenheit **1.0.x or 1.1.x**. FFX VR 0.3.0 is tested with the official releases **v1.1.0** (recommended) and
**v1.0.0**, and is still built against `Fahrenheit.Sdk` 1.0.0, so that one build loads into both. The alpha releases of
Fahrenheit do not work with it: the tools stop and say so.

1. Download `fahrenheit_release_windows_v1.1.0.zip` (the Windows one: a Linux zip sits next to it) from its
   [releases page](https://github.com/fahrenheit-crew/fahrenheit/releases/tag/v1.1.0)
   (under *Assets*). There's no need to extract it.
2. Install it:
   ```
   powershell -ExecutionPolicy Bypass -File .\tools\install-fahrenheit.ps1 -Zip <path to the zip>
   ```
   It empties `<game>\fahrenheit\bin`, copies the release in (its launcher `fhstart.exe` and `legal\` too), makes
   sure `mods\loadorder` exists, and shows the version it installed, e.g.
   `Fahrenheit 1.1.0 (c649d29, official release)`. It never touches your Fahrenheit
   config, saves or mods. That is also how to update an older Fahrenheit (1.0.0 to 1.1.0 is optional: both work).

**Updating from FFX VR 0.1.0-alpha.2 or older (Fahrenheit 1.0.0-alpha12).** Update both together: FFX VR 0.1 does not
work on Fahrenheit 1.x, nor FFX VR 0.2 and later on the old Fahrenheit. Your saves, settings and other mods are kept.

- **From the release zip** (players): close the game; delete the folder `<game>\fahrenheit\bin` (only `bin`); extract
  `fahrenheit_release_windows_v1.1.0.zip` into `<game>\fahrenheit\`, so that its `bin` folder becomes
  `<game>\fahrenheit\bin`; extract the new FFX VR zip and double-click its `Install.cmd` (it offers to install the .NET 11
  runtime and the Visual C++ Redistributable, asking first); then `Check setup.cmd` (no FAIL lines) and `Play.cmd`.
- **From source**: `install-fahrenheit.ps1 -Zip <path to the zip>` above does the `bin` part; install the .NET 11 SDK and
  runtimes and the Visual C++ Redistributable (step 1), then `build-mod.ps1` (step 6), `.\tools\check-setup.ps1` and
  `run-ffx.ps1`.

Your settings move by themselves at the first start (step 6).

Fahrenheit 1.x can also live in a folder of its own. The tools use `<game>\fahrenheit` unless you name another
folder: `$env:FFXVR_FH_DIR = 'D:\Games\Fahrenheit'`, or the line `$FfxvrFhOverride = 'D:\Games\Fahrenheit'` in
`tools\paths.local.ps1`. It must be a full path (`D:\...` or `\\server\share\...`) to the folder with
`bin\fhstage0.exe` in it; the tools stop if it is not.

### Building Fahrenheit from source (optional)

Only for trying another Fahrenheit commit, or if the release zip is not an option. It needs
the vcpkg parts of step 1. It rewrites `_ext\fahrenheit\artifacts`, so it **replaces the build that
`install-fahrenheit.ps1` without `-Zip` installs**: if you keep an older source build there as a fallback,
back up `_ext\fahrenheit\artifacts\deploy\rel\bin` first.

```
powershell -ExecutionPolicy Bypass -File .\tools\build-fahrenheit-full.ps1
powershell -ExecutionPolicy Bypass -File .\tools\install-fahrenheit.ps1
```

- The first script clones Fahrenheit into `_ext\fahrenheit` and builds it, by default at the
  tested release (`-Commit <hash or tag>` picks another). It ends with **RESULT: OK** or
  **RESULT: FAILED** (exit code 1), below a list of the four loader files (`fhstage0.exe`,
  `fhstage1.dll`, `minhook.x32.dll`, `nethost.dll`). MSBuild itself may report exit code 1
  because it can't copy three debugging DLLs (`dbghelp.dll`, `dbgcore.dll`, `symsrv.dll`) when
  the Debugging Tools for Windows aren't installed; the script recognises exactly that and says
  so. `-Latest` builds Fahrenheit's newest code instead, which is untested with this mod.
- The second script (without `-Zip`) copies that build into `<game>\fahrenheit\` and says
  `built from source`.

---

## 5. Install the frame-rate mod (recommended)

FFX runs at 30 fps internally. [FFX-60fps](https://github.com/peternguyenst/FFX-60fps) draws
60 (or 90) by smoothing between frames, which matters a lot in VR. It is optional. Players install it per its own
README: use its latest release, and **set `CFG-MENU=0` in the `[rows]` section of `fps60.ini`** in the game folder
(`Install.cmd` offers to do it). With CFG-MENU on (FFX-60fps's default), its rows in the game's Config page start too
early under Fahrenheit and the game closes at startup. What you lose: FFX-60fps's rows in the game's Config page; its
settings stay in `fps60.ini`. Tested with FFX-60fps 0.13 and `CFG-MENU=0` on the developer's setup. Set **`PERF-002=0`**
there too (`Install.cmd` offers it in the same question): with it on (its default), FFX-60fps takes the headset's frame
pacing for a slow PC and steps the frame rate down (90 to 60), mostly in battles.

Developers can build it from source instead. The script builds FFX-60fps's newest code (or the checkout in
`_ext\FFX-60fps` with `-NoUpdate`) and always writes `CFG-MENU=0` and `PERF-002=0` (`docs/setup.md`, "Frame rate: the
FFX-60fps mod"):

```
powershell -ExecutionPolicy Bypass -File .\tools\build-fps60.ps1 -Fps 60
```

`-Uninstall` removes it.

---

## 6. Build and install FFX VR

```
powershell -ExecutionPolicy Bypass -File .\tools\build-mod.ps1
```

This downloads the OpenXR loader from NuGet, builds both halves of the mod, copies them to
`<game>\fahrenheit\mods\ffxvr\` and adds `ffxvr` to Fahrenheit's load order. The Fahrenheit SDK
the mod builds against comes from nuget.org into `_ext\nuget` (`src\managed\nuget.config`), so
the first build needs the network; the build log names where each Fahrenheit package came from.
Run it again after every `git pull`. Your settings are kept: since 0.2.0-alpha.1 they are not in the mod folder but in
Fahrenheit's global state file for the mod, `<game>\fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule` (the same
`key=value` text `ffxvr.ini` had, under a `[settings]` line; at its first start the mod moves an old `ffxvr.ini` there and
renames it `ffxvr.ini.migrated`). Change settings in F8. To reset them, delete or rename that file with the game closed
(the game holds it open while it runs). Edit it by hand with the game closed; at the next start a bad value is ignored and
listed in the module log (`FFXVR.FFXVRModule.log` in the session's logs folder).

Your own hand packs and the 3D movie data (FMV depth) are in the same folder since 0.2.0-alpha.2, in
`<game>\fahrenheit\state\global\ffxvr\hands\` and `<game>\fahrenheit\state\global\ffxvr\fmvdepth\`; the mod moves them there
from the mod folder at its first start (renamed, nothing deleted) and still reads one it could not move. A build and a
deploy never touch that folder. **To keep your settings, hands and 3D movie data, copy
`<game>\fahrenheit\state\global\ffxvr\`.** The developer captures (F8 > Developer > Captures, Measure) go into the session's
logs folder with the logs since 0.2.0-alpha.2.

---

## 7. Optional extras

| What | Command |
|---|---|
| **VR render resolution**: 2560×1440 instead of 4K; much lighter on the GPU. (Anti-aliasing is handled by the mod: 4× by default, in F8 > View > Graphics & performance) | `.\tools\game-settings.ps1 -Profile vr` (`-Profile flat` restores yours) |
| **Your existing saves**: Fahrenheit keeps its own save slots | `.\tools\import-steam-saves.ps1` copies your normal saves in (it never replaces a VR save unless you pass `-Force`); `.\tools\export-save-to-steam.ps1` copies one back |
| **Your own VR hands** from a model you own (Python 3 + numpy; README.md, "VR hands and your own hands"). The pack goes into `<game>\fahrenheit\state\global\ffxvr\hands\` (FFX VR's folder in Fahrenheit's state folder), never into this repository: the importer refuses a git checkout | `.\tools\import-hands.ps1 "<model>.obj" -Name mine` |

Prefix each with `powershell -ExecutionPolicy Bypass -File`.

### The Re-Remastered texture pack (optional; read the caution first)

- **Performance:** the pack caused performance problems in VR on the developer's PC (an RTX 3080 Ti). It is **not
  recommended unless your hardware is stronger than that.**
- **Disk space:** the Medium (2.5x) pack is about **18 GB** of loose files once installed, on top of the downloaded
  archive, which is a big download itself. `-Compress` turns on NTFS compression for the pack's folder, which roughly
  halves the installed size.

If you still want it: download it yourself from
[Nexus](https://www.nexusmods.com/finalfantasyxx2hdremaster/mods/244). Do **not** install its External File Loader;
Fahrenheit serves the files instead.

```
powershell -ExecutionPolicy Bypass -File .\tools\install-texture-pack.ps1 -Archive "<path to the .7z>" -Compress
```

`-Uninstall` removes it again.

---

## 8. Play

**Your saves first.** Fahrenheit keeps its own set of saves, so your normal saves do **not** show in the load screen
until you copy them in (game closed; your Steam saves are not touched):

```
powershell -ExecutionPolicy Bypass -File .\tools\import-steam-saves.ps1
```

Without it the load list is empty and you would have to start a new game.

1. On the PC, start the **Virtual Desktop Streamer**. Put on the headset and connect to the
   PC in Virtual Desktop.
2. Launch the game **through Fahrenheit**, not from Steam:
   ```
   powershell -ExecutionPolicy Bypass -File .\tools\run-ffx.ps1
   ```
   This also collects the logs into `logs\` when the game closes, which is what to send with a
   bug report. It starts Fahrenheit as `fhstage0.exe "<full path to FFX.exe>"`, so it works wherever Fahrenheit is.
3. The FFX VR window is already open when the game starts for the first time (**F8** hides and shows it; in the
   headset, the left grip held + the left menu button does the same). Tick **Headset** (top left), and View >
   Starting > **Start in the headset** if you want it on from the next launch.
4. The headset starts in the **seat** view (the game's own camera position, your head free to look around). Press
   **right grip + right stick click** (or **End**) for first person: your hands appear there. With "Start in the
   headset" ticked, the next launch starts in first person.
5. In the headset the F8 menu is a panel in the room. Open or close it from the controllers: hold the **left grip**,
   then press the **left menu button**. Point at it with either controller: the trigger clicks, the stick scrolls;
   squeeze a grip on it to move it. **Bring here** (or Home) puts it in front of you again.

### Virtual Desktop settings

- **Refresh rate: 90 Hz with FFX-60fps at `fps=90`** (recommended on an RTX 3080 Ti, with the game and the desktop at
  2560x1440 and the mod's anti-aliasing at 4x), or 120 Hz with `fps=60` (it works, but characters near you can ghost
  during stick turns while you move). The old "avoid 90 Hz" was for `fps=60` at 90 Hz, where the game falls back to 30.
- **SSW (Synchronous Spacewarp): Disabled**, not "Always" (Auto is not tested with this build).
  The mod fills the refreshes between game frames itself, turned with the stick, so stick turns
  should be as smooth as head turns ("Extra-smooth stick turning (headset rate)" in F8 > Controls, on
  by default; the `sr:` lines in `ffxvr_diag.log` show what it does).
- Set the game's **V-Sync off** (the headset paces the frames).
- **Quit through the game's menu**, not by closing the window.
- Play **seated**.

### Controls

The VR controllers act as the gamepad ("Use the VR controllers as the gamepad" in F8 >
Controls, on by default). A normal gamepad works too.

![The controllers: what every button does](docs/img/controls.png)

![The chords and gestures the mod adds](docs/img/controls-chords.png)

| Action | Controllers | Keyboard |
|---|---|---|
| Recentre the view | Hold the **Meta** (system) button | **Home** |
| Turn | Right stick: smooth turning, at the turn speed set in F8 > Controls (there is no snap turning) | Numpad 1 / 3 |
| Change view: first person → third person → diorama | **Right grip + right stick click** | **End** |
| 3D cinema screen on / off (the game's camera on the big screen, in 3D, as in blitzball) | **Right grip + left stick click** | **Delete** |
| 3D cinema screen: nearer / farther; smaller / bigger | Hold a grip and push that hand's stick down / up; hold both grips and move your hands together / apart | |
| Reset the view (third person / diorama) | **Left grip + left stick click** | |
| Battle: look through the next party member | **Left grip + right stick click** | **Insert** |
| Battle: switch characters (LB) / scroll the turn order back (RB) | A **quick squeeze** of the left / right grip (in the diorama a held grip still grabs) | |
| Battle: Defend | **Y** | |
| Fahrenheit's save / load screen | Left stick, **A** / **B**, grips page the list | |
| The overlay (F8 menu) | Hold the **left grip**, then press the **left menu button** | **F8** |
| Fahrenheit's own settings (not FFX VR's; FFX-60fps uses the key too) | | **F7** |
| Seat and diorama views: grab the world | Hold a grip and move your hand; both grips also turn, tilt and scale | |
| First person, field: press confirm (A) by reaching | Squeeze a grip and push that hand forward about 10 cm ("tap to press action", F8 > Hands > gestures) | |
| Djose's cloister: take or place a sphere | Squeeze the grip of the hand at the labelled sphere or socket | |
| The F8 menu panel | Point at it; **trigger** clicks, **stick** scrolls; a grip on it moves it, both grips resize it | Mouse |

Leave these alone, they belong to Virtual Desktop: **both stick clicks together** (its overlay) and a **long press or
double tap of the left menu button** (its menu).

### What to expect

- **Field and battles**: first person (with your body hidden), third person behind the
  player, or a tabletop **diorama** you can grab and scale with the grips. In battle, first
  person follows whoever is on the field, and the summoner during a summon; the battle diorama
  is a table centred on the fight, and each battle starts from its default view.
- **Your hands**: in first person a pair of gloved hands at the controllers (VR hands, on by default
  when there are no settings yet; settings kept from an earlier build keep their own value: F8 >
  Hands > "VR hands: your own hands at the controllers"). In Djose's Cloister of Trials you take and
  place the spheres with them; the Destruction Sphere and the other cloisters still use the A button.
- **Overdrives**: F8 > Overdrives has the gestures (Lulu's Fury by circles; Auron's Bushido by cutting
  targets, "strike the targets", on by default; "Practice targets" needs no battle).
- **Menus, dialogue, the battle command window**: on a panel in front of you.
- **2D screens and movies**: a large flat virtual screen.
- **Blitzball**: a large **stereo 3D screen** showing the game's own camera, with automatic
  depth. "everywhere" in F8 > Movies > 3D cinema screen uses this screen for the whole game
  instead. On it, subtitles and menus sit a little in front of the picture ("Cinema text" in
  F8 > View or Movies).

---

## 9. When something goes wrong

| Symptom | Try |
|---|---|
| The game starts flat, nothing in the headset | Is Virtual Desktop connected *before* launch? Is **Headset** ticked in the F8 overlay? Does `logs\prereqs.txt` show VDXR as the 32-bit runtime? |
| Fahrenheit doesn't start at all | Not as administrator. Re-run `install-fahrenheit.ps1 -Zip <zip>` (step 4); it prints the installed version. Are the .NET 11 x86 runtime and the Visual C++ Redistributable x86 installed (step 1)? `.\tools\check-setup.ps1` checks both. Check `logs\run-*.txt`. |
| Fahrenheit starts but the mod doesn't load (no F8 overlay) | `<game>\fahrenheit\mods\loadorder` must list `ffxvr` on a line of its own; `build-mod.ps1` adds it. Fahrenheit's mod manager writes that file again when you press Play in it: close the manager before you build or install. `.\tools\check-setup.ps1` also reads Fahrenheit's newest log for a hook that could not be installed. |
| The game freezes for up to a minute | Fahrenheit 1.0 is writing a crash log and a dump into `<game>\fahrenheit\crash\`. It does that for a crash, and also for an error that was handled, so one can appear without a crash. Let it finish. |
| Black for a few seconds at some scene changes | The headset should now keep showing the last picture (head-tracked) while the game loads. If it still goes black, send the logs: the `sr:` lines in `ffxvr_diag.log` say why. |
| Ghosting when turning with the stick | At 120 Hz with `fps=60` characters near you can ghost during stick turns while you move; 90 Hz with `fps=90` has none. Otherwise: is "Extra-smooth stick turning (headset rate)" ticked in F8 > Controls > Turning, and SSW Disabled? |
| Blurry, or a lower resolution than usual | The F8 overlay says "Game renders at ..., below the headset's per-eye ..." when this is the cause. Two ways to get there: (1) the monitor was off or asleep when the game started: in fullscreen the game then only got Virtual Desktop's virtual display, often 1920x1080. Keep the monitor on when you start the game, raise the virtual display's resolution in the Virtual Desktop Streamer if your version offers it, or use a 4K HDMI/DisplayPort dummy plug. (2) The game's own resolution is set lower than the headset's per-eye size (for example 2560x1440 from `game-settings.ps1 -Profile vr` with a high Virtual Desktop quality preset): raise it with `game-settings.ps1 -Width 3200 -Height 1800`, or lower the quality preset. |
| Everything broke after a Steam update | A game patch moves the addresses Fahrenheit hooks. Wait for a Fahrenheit release that supports the new version (and an FFX VR update that names it). |

For a bug report (an issue in this repository, never on Fahrenheit's pages), send the zip of Fahrenheit's logs folder
of that session (`run-ffx.ps1` makes it: `logs\run-*-fahrenheit-logs-<session>.zip`; the folder is
`<game folder>\fahrenheit\logs\<yyyyMMdd_HHmmss>\`, the session's start in UTC), the newest `logs\run-*.txt` and the
`logs\run-*-gamelogs` folder next to it, plus a description of what you saw.
`run-ffx.ps1` copies that run's `fahrenheit\crash\*.log` files into the gamelogs folder (never a `.dmp`). They contain
your Windows user name: look before you post one publicly, and send a `.dmp` only privately.
[docs/tester-checklist.md](docs/tester-checklist.md) lists what to try and what to send back.

### Logging

A fresh install logs little: `ffxvr_diag.log` (events and errors, at most 4 MB a session) and `ffxvr_native.log`, both
in Fahrenheit's logs folder for the session (`<game folder>\fahrenheit\logs\<session>\`, next to Fahrenheit's own logs
and the module log; in the mod folder only when that folder is not found, and the log's first line says so). FFX VR
installs no crash handler of its own for players; `diag_crash_lastwords` (F8 > Developer) is a developer's option, and
Fahrenheit's `--extdbg` switch is never for normal play. With the game closed:
`.\tools\set-logging.ps1 -Profile Verbose` only logs more (the periodic summaries and the load: lines; log cap
64 MB): that is the one to ask testers for. `.\tools\set-logging.ps1 -Profile Dev` turns on the developer's
diagnostics (also build-7's hooks and watchdog, the load profiler's sampler, battle-transition lines, the
HD-cache pool hooks and the ntdll reservation patch: they cost frame time and change how the game runs; the research
logs under F8 > Developer > Inspect, for spheres, weapons and battle commands, are separate switches it leaves alone) and
`.\tools\set-logging.ps1 -Profile Release` turns them all off again. Both edit the settings in place (the global state
file, or an old `ffxvr.ini` the mod has not moved yet) with the game closed, and keep a copy of the file as it was next to it (`<file>.set-logging.bak`, one, replaced each time). The F8 overlay's header shows an amber "log: N on" while any is on (hover it for the list).
