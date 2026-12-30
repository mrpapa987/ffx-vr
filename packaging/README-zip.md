# FFX VR {VERSION}

VR for **FINAL FANTASY X HD Remaster** (Steam, PC). Alpha: expect rough edges.
Built from commit `{COMMIT}` on {DATE}.

Tested on one setup only: Windows 11, an RTX 3080 Ti, and a **Quest 3 over Virtual Desktop
(VDXR)**. Anything else is untested.

> An unofficial fan mod, not affiliated with Square Enix. You need your own copy of
> FINAL FANTASY X/X-2 HD Remaster on Steam. No game files are included.

---

## Quick start (double-click)

1. **Before extracting**, right-click the downloaded zip > *Properties*, tick **Unblock** at the bottom (if it is there) and
   press OK: then Windows does not warn about each file you extracted. Then **extract** it (right-click > *Extract All*)
   **anywhere outside the game folder**, e.g. into `Documents`. Not as administrator, and not into a folder whose name
   has `[` or `]` in it.
2. Install **Fahrenheit 1.1.0** (section 2) first; a Fahrenheit 1.0.x you already have works too (updating it to 1.1.0
   is optional). **You had FFX VR 0.1.0-alpha.2 or older? Then Fahrenheit must be updated too**: section 2, "Updating
   from an older Fahrenheit", has the steps. Your saves, settings and other mods are kept. FFX-60fps is optional
   (section 3).
3. Open the extracted `ffx-vr-{VERSION}` folder and **double-click `Install.cmd`**. **Read what it says.** It checks what
   Fahrenheit needs on the PC (section 1: the .NET 11 runtime and the Visual C++ Redistributable). If something is
   missing it lists it, says where it comes from, and asks "Install them now? [y/N]": `y` installs it from Microsoft
   through winget, Enter leaves it to you. It does not install the mod while Fahrenheit or one of the x86 (32-bit) parts
   is missing. It ends with a list of checks (PASS / WARN / FAIL) with a one-line fix under each problem.
4. Start the Virtual Desktop Streamer and connect the headset, then **double-click `Play.cmd`** to start the game.
   Leave its window open while you play.

**Something's wrong? Double-click `Check setup.cmd` and send its output** (it is also saved in this folder's `logs\`).

**Don't double-click the `.ps1` files** in `tools\`: Windows opens them in Notepad. The `.cmd` files run them for you.
The PowerShell commands in the sections below do the same, if you prefer a terminal.

**"Windows protected your PC"?** That blue SmartScreen screen (or an "Open File - Security Warning" asking whether to run
the file) appears for files downloaded from the internet that are not code-signed, and FFX VR's files are not
code-signed. Click **More info**, then **Run anyway** (or **Run**). Unblocking the zip before extracting it (step 1)
avoids it.

### Extras (all optional; section 6 has the details)

- **VR hands**: on by default in first person (F8 > Hands).
- **Your own hands**: drag a character model `.obj` you own onto **`Make my hands.cmd`**; then F8 > Hands > hand model >
  rescan, and pick it. Keep the pack private.
- **3D movies**: double-click **`Make 3D movies.cmd`** (an NVIDIA GPU, about 40 minutes, once), then tick F8 > Movies >
  **Movies in 3D**. The depth is made from your copy of the game and stays private.
- **The target and overdrive art**: the separate `ffxvr-target-art-{VERSION}.zip` on the release page; extract it over
  this folder and run `Install.cmd` again.
- **Your existing saves**: `tools\import-steam-saves.ps1` copies your normal saves in (section 5 says why you want it).
- **A lighter resolution** (2560x1440, much easier on the GPU): `tools\game-settings.ps1 -Profile vr -Fps 90`.
- **HD textures**: not recommended (performance, disk space).

---

## What's in this zip

| | |
|---|---|
| `Install.cmd` | Double-click: installs or updates the mod (runs `tools\install-mod.ps1`) |
| `Play.cmd` | Double-click: starts the game through Fahrenheit (runs `tools\run-ffx.ps1`) |
| `Check setup.cmd` | Double-click: checks your setup and says what to fix; changes nothing (runs `tools\check-setup.ps1`) |
| `Make my hands.cmd` | Drag a model `.obj` onto it (or double-click it): makes VR hands from a model you own (runs `tools\import-hands.ps1`; section 6) |
| `Make 3D movies.cmd` | Double-click: makes the depth for "Movies in 3D" from your copy of the game (runs `tools\convert-fmv-depth.ps1`; section 6) |
| `mod\ffxvr\` | The mod itself (copied into the game folder by the installer) |
| `tools\install-mod.ps1` | Installs, updates or uninstalls the mod, and checks what's missing |
| `tools\check-setup.ps1` | The setup check: a PASS / WARN / FAIL list with a fix for each problem, saved to `logs\setup-check-*.txt` |
| `tools\run-ffx.ps1` | Starts the game through Fahrenheit and collects logs for bug reports (`-Desktop 2560x1440`: the desktop at that size while the game runs) |
| `tools\desktop-res.ps1` | Lists your display's sizes, and switches the desktop to one and back (section 6) |
| `tools\set-logging.ps1` | Turns the mod's verbose log on for a bug report (`-Profile Verbose`) and every diagnostic off again (`-Profile Release`) |
| `tools\game-settings.ps1`, `import-steam-saves.ps1`, `export-save-to-steam.ps1`, `install-texture-pack.ps1` | Optional extras (section 6) |
| `tools\import-hands.ps1`, `tools\hands\` | VR hands: make a hand pack from a model you own (section 6) |
| `tools\convert-fmv-depth.ps1`, `tools\fmvdepth\` | 3D movies: the converter that makes the movies' depth on your PC (section 6); it holds no depth itself |
| `docs\img\controls.png`, `controls-chords.png` | The controller diagrams: every button, and every chord and gesture the mod adds (section 5) |
| `TESTING.md` | For testers: what to try in about an hour, and what to send back |
| `LICENSE`, `THIRD-PARTY-NOTICES` | Licences (MIT for FFX VR; Apache-2.0 for the bundled OpenXR loader) |

Extract it **anywhere outside the game folder**, e.g. `Documents`. Inside you'll find a folder
`ffx-vr-{VERSION}` with this README, the five `.cmd` files and `tools\` in it. The `.cmd` files are all most players
need. **If you use the commands below instead, run them from that folder**: open it in Explorer, then right-click an
empty spot > *Open in Terminal* (on Windows 10, Shift+right-click > *Open PowerShell window here*), then type or paste
the command shown and press Enter. **Not as administrator**: Fahrenheit refuses to start when elevated. Pick a folder
whose name has no `[` or `]` in it: Windows PowerShell may not run scripts from there.

---

## 1. What you need

| | |
|---|---|
| **FINAL FANTASY X/X-2 HD Remaster** (Steam) | The current version, after the 1 October 2026 patch. Run it normally once first. |
| **A Quest headset and [Virtual Desktop](https://www.vrdesktop.net/)** | Virtual Desktop on the headset, and the **Virtual Desktop Streamer** on the PC. |
| **VDXR as the OpenXR runtime** | In the Streamer app on the PC, choose **VDXR** as the OpenXR runtime. That (a Quest + Virtual Desktop) is the tested setup. **SteamVR** is experimental: the mod has Steam Frame and Valve Index controller bindings; the Steam Frame has been confirmed working by a tester, the Valve Index is untested (testers welcome; section 5, Controls). |
| **.NET 11 runtime**, x86 (32-bit) and x64 | **The x86 one is required**: the game is 32-bit, even on 64-bit Windows. The x64 one is recommended: only Fahrenheit's own launcher and mod manager need it. **`Install.cmd` offers to install what is missing**: it shows what it would install, from where (Microsoft, through winget) and the commands, and installs only if you answer `y` (Windows may then show a UAC prompt). Or yourself, in a terminal: `winget install --id Microsoft.DotNet.Runtime.11 --architecture x86 -e --source winget` (and the same with `x64`), or from Microsoft's [.NET 11 download page](https://dotnet.microsoft.com/download/dotnet/11.0): ".NET Runtime", Windows x86 and x64. |
| **Visual C++ Redistributable**, x86 (32-bit) and x64, version 14.52.37029 or later | Fahrenheit needs a recent one; an older one already on the PC is not enough. The x86 one is required, the x64 one recommended, as for .NET. `Install.cmd` offers it in the same question. Or yourself: `winget install --id Microsoft.VCRedist.2015+.x86 -e --source winget` (and `Microsoft.VCRedist.2015+.x64`), or from Microsoft's [latest supported Visual C++ Redistributable](https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist) page. |
| **Fahrenheit** {FAHRENHEIT_RELEASE}, the mod loader | See section 2. |
| **FFX-60fps** (recommended) | See section 3. |
| **A GPU that renders the game twice per frame** | Tested on an RTX 3080 Ti only. `tools\game-settings.ps1 -Profile vr` (section 6) makes it much lighter. |

Not needed, and not recommended on that class of hardware: the Re-Remastered HD texture pack (section 6 says why).

---

## 2. Fahrenheit (read this first)

FFX VR runs inside [Fahrenheit](https://github.com/fahrenheit-crew/fahrenheit), a separate
project that isn't included in this zip. It installs into `<game folder>\fahrenheit\`. This
build needs Fahrenheit **1.0.x or 1.1.x**; release **{FAHRENHEIT_RELEASE}** (commit `{FAHRENHEIT_COMMIT}`) is the
recommended one. It was tested with {FAHRENHEIT_RELEASE} and with v1.0.0. The older alpha releases do not work with it:
`Install.cmd` and `Check setup.cmd` say so when they find one. On a 1.0.x they say that {FAHRENHEIT_RELEASE} is
recommended, and how to update (optional).

### A new install

1. Download `fahrenheit_release_windows_{FAHRENHEIT_RELEASE}.zip` from the
   [Fahrenheit releases page](https://github.com/fahrenheit-crew/fahrenheit/releases/tag/{FAHRENHEIT_RELEASE})
   (under *Assets*). It is the Windows zip; the Linux zip next to it is not for this.
2. Extract the zip so that its `bin` folder becomes `<game folder>\fahrenheit\bin`. Watch out:
   Explorer's *Extract All* suggests a new folder named after the zip
   (`...\fahrenheit\fahrenheit_release_windows_{FAHRENHEIT_RELEASE}\bin`), so remove that last part of the
   path and extract to `<game folder>\fahrenheit\` (make the `fahrenheit` folder first if there is none).

### Updating from an older Fahrenheit

From Fahrenheit 1.0.x (FFX VR 0.2) the update is optional. From 1.0.0-alpha12 (FFX VR 0.1.0-alpha.2 and older) it is
needed, together with FFX VR. Your saves, settings and other mods are kept (in `saves`, `state`, `config`, `mods`
next to `bin`).

1. Close the game. Delete the folder `<game folder>\fahrenheit\bin`. Only `bin`.
2. Download `fahrenheit_release_windows_{FAHRENHEIT_RELEASE}.zip` and extract it into `<game folder>\fahrenheit\`
   (steps 1 and 2 above), so that its `bin` folder becomes `<game folder>\fahrenheit\bin`.
3. Extract this zip and double-click its `Install.cmd`. It offers to install what Fahrenheit needs (section 1: the
   .NET 11 runtime and the Visual C++ Redistributable; it asks first).
4. Double-click `Check setup.cmd`: no FAIL lines.
5. Double-click `Play.cmd`.

Coming from FFX VR 0.1, your settings move by themselves at the first start: from `mods\ffxvr\ffxvr.ini` into Fahrenheit's state folder (the
old file is renamed `ffxvr.ini.migrated`; section 4, "Where your settings are"). F8 is still where you change them.

### Right and wrong

Right is:

```
<game folder>\                  the folder with FFX.exe in it
    FFX.exe
    fahrenheit\
        fhstart.exe              Fahrenheit's own launcher (FFX VR does not need it)
        bin\
            fhstage0.exe
            fhstage1.dll
            (and the rest of Fahrenheit's files)
        legal\
        mods\                    made by Install.cmd when it is not there yet
```

Wrong: `fahrenheit\fahrenheit_release_...\bin\`, a `bin` folder straight in the game folder, or Fahrenheit's files in
`fahrenheit\` without the `bin` folder. The installer and `Check setup.cmd` check that `fahrenheit\bin\fhstage0.exe` is
there, show the Fahrenheit version they found, and name these mistakes.

### Fahrenheit's mod manager

Fahrenheit 1.x has its own launcher, `fhstart.exe`, which opens its mod manager. You do not need either for FFX VR:
`Install.cmd` installs the mod and `Play.cmd` starts the game. `Play.cmd` starts it exactly as the manager's Play does
(Fahrenheit's stage 0, `fhstage0.exe`, from `fahrenheit\bin` with the game's full path) and adds the log collection. The
manager's Play works too, and FFX VR loads the same way, but then the logs are not collected and zipped for you. If you
use the manager:

- **Close it before you run `Install.cmd`.** When you press Play in it, it writes the load order again from the list it
  read when it started, so a mod installed meanwhile would be dropped. `Install.cmd` does not run while it is open.
  After an install, a manager that is open (or was left open) must read the mods again: choose
  *Mods > Refresh Installed Mods* in it before you press Play.
- It can install FFX VR too: *Mods > Install Mod*, then pick `mod\ffxvr\ffxvr.manifest.json` in this folder, or the
  release's separate **`ffxvr.zip`** (the mod folder alone, made for the manager). That is how Fahrenheit installs any
  mod, but we have not tested it: it only copies the mod's files and runs none of our checks (the .NET 11 and Visual C++
  x86 runtimes, the Fahrenheit version, the OpenXR runtime; nothing is offered for install). Double-click
  `Check setup.cmd` in this folder afterwards: it checks all of that and changes nothing. The optional target art is
  not in `ffxvr.zip`: install it with `Install.cmd` (section 6).
- **Start VR with `Play.cmd` all the same.** It collects the logs a bug report needs, and zips the session's logs folder.
- The launcher and the manager need the x64 .NET 11 runtime and the x64 Visual C++ Redistributable (section 1).

### Fahrenheit in another folder

Fahrenheit 1.x can also live in a folder of its own, outside the game folder. `<game folder>\fahrenheit\` is the only
place FFX VR is tested with. To use another, tell the tools where it is: create `tools\paths.local.ps1` containing the
line `$FfxvrFhOverride = 'D:\Games\Fahrenheit'` (the folder that has `bin` in it), or set `FFXVR_FH_DIR` for one
window. It must be a full path: a drive letter first (`D:\...`), or a network share (`\\server\share\...`). Every tool
then uses that folder, and stops with a message if the path is not a full one or `bin\fhstage0.exe` is not in it.

Developers can build Fahrenheit from source: see `INSTALL-ALPHA.md` in the
[FFX VR repository](https://github.com/mrpapa987/ffx-vr).

---

## 3. FFX-60fps (recommended)

The game runs at 30 fps. [FFX-60fps](https://github.com/peternguyenst/FFX-60fps) draws 60 or 90 by
smoothing between frames, which makes a big difference in VR. Install it per its own README
(its files go next to `FFX.exe`: `dbghelp.dll`, its loader, `fps60_ffx.dll` and `fps60.ini`), with **`fps=90`** in its
`fps60.ini` for Virtual Desktop at 90 Hz (recommended, section 5), or `fps=60` for 120 Hz.
`tools\game-settings.ps1 -Profile vr -Fps 90` sets that line for you.

**Which version, and one setting:** FFX-60fps is optional. Use its latest release (from FFX-60fps's own page, linked
above), and **set `CFG-MENU=0` in the `[rows]` section of `fps60.ini`** in the game folder: add the line under the
`[rows]` line already in the file (or change the CFG-MENU line there if it has one; a second `[rows]` does not count,
FFX-60fps reads only the first), with the game closed. `Install.cmd` offers to do it for you (it asks
first, and keeps a copy of the file as `fps60.ini.ffxvr-bak`), and `game-settings.ps1 -Fps` sets it too. Why: with
CFG-MENU on (FFX-60fps's default), its rows in the game's Config page start too early under Fahrenheit and the game
closes at a white window right after starting. What you lose: FFX-60fps's rows in the game's Config page; its settings
stay in `fps60.ini` (edit them there). Tested with FFX-60fps 0.13 and `CFG-MENU=0` on the developer's setup.
**And a second setting for VR: `PERF-002=0`**, in the same `[rows]` section. FFX-60fps's PERF-002 row (on by default;
its own `fps60.ini` has the line `PERF-002=1`) steps the frame rate down, from 90 to 60 for example, when it thinks the PC
cannot keep up. In VR it takes the headset's frame pacing for a slow PC and holds the lower rate, mostly in battles. With
`PERF-002=0` it keeps the `fps=` you set; if your PC really cannot hold that, set a lower `fps=` instead. `Install.cmd`
offers this one too, in the same question, and `game-settings.ps1 -Fps` sets it.
`Check setup.cmd` lists the FFX-60fps it finds (it cannot tell one version from another), checks the CFG-MENU and
PERF-002 lines, and reports that crash when the last run's log shows it. To play without FFX-60fps: with the game closed, move
`fps60_ffx.dll` and `dbghelp.dll` out of the game folder (into a folder of their own, so you can put them back).

---

## 4. Install FFX VR

**Double-click `Install.cmd`** in the extracted folder (or, in a terminal in that folder:)

```
powershell -ExecutionPolicy Bypass -File .\tools\install-mod.ps1
```

It finds the game through Steam, checks the list in section 1, copies the mod into
`<game folder>\fahrenheit\mods\ffxvr\` (making `mods\` if needed) and adds `ffxvr` to Fahrenheit's load order
(`mods\loadorder`; it makes that file if Fahrenheit's zip brought none).

- **What stops it:** no Fahrenheit, a Fahrenheit older than 1.0.0 (it prints the update steps of section 2), a missing
  .NET 11 **x86** runtime, or a missing or too old Visual C++ Redistributable **x86**. The mod could not load without
  them, so it installs nothing and prints the fix. (`Install.cmd -Force`, from a terminal, installs anyway when
  Fahrenheit or an x86 part is there but was not found. It does not override an older Fahrenheit.)
- **What is only a warning:** a missing x64 .NET 11 runtime or x64 Visual C++ Redistributable. Only Fahrenheit's own
  launcher and mod manager need those.
- **The offer:** everything missing of those four is listed in one question, "Install them now? [y/N]". It installs
  only on `y`. For a script: `install-mod.ps1 -InstallPrereqs` is that yes, so with it the missing parts are installed
  without a question. Without it, and with no console to ask in (or with `-NonInteractive`), nothing is installed.
- **If winget fails** for one of them, the install goes on with the others, and one line names what is still missing
  and the page to download it from yourself.
- **FFX-60fps's CFG-MENU and PERF-002:** with FFX-60fps installed and its CFG-MENU row on, it says why that closes the
  game at startup (section 3); with its PERF-002 row on, why that steps the frame rate down in VR. Then it asks once,
  e.g. "Set CFG-MENU=0 and PERF-002=0 in fps60.ini now? [y/N]" (naming only the rows that are on). Only on `y` does it
  copy `fps60.ini` to `fps60.ini.ffxvr-bak` (once) and change or add those lines under `[rows]`; the rest of the file
  stays as it was. For a script: `install-mod.ps1 -SetFps60CfgMenuOff` is the yes for CFG-MENU and
  `-SetFps60Perf002Off` for PERF-002. With `-NonInteractive` alone it only prints the advice.
- **It does not run while** the game or Fahrenheit's mod manager is open: close them first (and if you open the manager
  after the install, choose *Mods > Refresh Installed Mods* in it before Play: section 2).
- It never deletes or replaces Fahrenheit's own files.

It ends with the same list `Check setup.cmd` prints: fix the **FAIL** lines; the **WARN** lines matter if
something doesn't work.

- **Game not found?** Tell it where the game is, either for this window only:
  `$env:FFXVR_GAME_DIR = 'D:\SteamLibrary\steamapps\common\FINAL FANTASY FFX&FFX-2 HD Remaster'`
  or permanently, by creating `tools\paths.local.ps1` containing the line
  `$FfxvrGameOverride = 'D:\SteamLibrary\steamapps\common\FINAL FANTASY FFX&FFX-2 HD Remaster'`.
  The folder must contain `FFX.exe`.
- **Where your settings are:** change them in F8. Since 0.2.0-alpha.1 they are kept in Fahrenheit's state folder, in
  `<game folder>\fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule` (a text file without an extension; Notepad opens it).
  At its first start the new version moves an old `ffxvr.ini` there once and renames the old file to
  `ffxvr.ini.migrated`; `Check setup.cmd` says where your settings are. Edit the file by hand only with the game closed.
- **Where your own data is (0.2.0-alpha.2):** in the same folder, not in the mod folder: your own hand packs in
  `<game folder>\fahrenheit\state\global\ffxvr\hands\`, the 3D movie data in `<game folder>\fahrenheit\state\global\ffxvr\fmvdepth\`.
  At its first start the new version moves them there from the mod folder (renamed; nothing is copied or deleted; one
  it cannot move stays where it was and is still used). `Check setup.cmd` says where they are. **To keep your settings,
  hands and 3D movie data, copy `<game folder>\fahrenheit\state\global\ffxvr\`** (with the game closed) somewhere safe.
  Updating from 0.2.0-alpha.1 with hands or 3D movies of your own: before you install, also copy
  `<game folder>\fahrenheit\mods\ffxvr\hands\` and `<game folder>\fahrenheit\mods\ffxvr\fmvdepth\` (they are moved at the
  first start).
- **Updating:** extract the new zip and double-click its `Install.cmd` (coming from 0.1.0-alpha.2 or older: Fahrenheit
  first, section 2). Your settings, own hands and 3D movie data are kept (the installer never creates, changes or deletes
  them). To start again from the defaults, delete or rename the settings file above with the
  game closed.
  Because your settings are kept, a new default does not reach you by itself. VR hands were off by default before
  0.1.0-alpha.1: the installer says so when your kept settings still have them off; tick F8 > Hands > "VR hands: your
  own hands at the controllers" to turn them on.
- **Uninstalling:** `install-mod.ps1 -Uninstall` removes the mod and its load-order line and lists what is
  left (old logs and captures in the mod folder); `install-mod.ps1 -Uninstall -Purge` deletes those too. Neither deletes
  your settings, your own hand packs or your 3D movie data (in Fahrenheit's state folder, above; a hand pack or the 3D movie
  data still in the mod folder is kept too): the installer says where they are (delete them yourself with the game closed
  if you want them gone). The logs are in Fahrenheit's `logs\` folder, one folder a session: delete those yourself when
  you like.
- **Coming from a test build?** If your kept settings have diagnostics on, the installer says so:
  `install-mod.ps1 -ResetLogging` turns them all off (a backup is made first), and `-DeleteLogs` removes old
  big logs (from before 0.2.0) and captures from the mod folder (since 0.2.0-alpha.2 new captures go into the session's
  logs folder; they are for developers).

---

## 5. Play

**Your saves first.** Fahrenheit keeps its own set of saves, so your normal saves do **not** show in the load screen
until you copy them in (game closed; your Steam saves are not touched):

```
powershell -ExecutionPolicy Bypass -File .\tools\import-steam-saves.ps1
```

Without it the load list is empty and you would have to start a new game.

1. On the PC, start the **Virtual Desktop Streamer**. Put the headset on and connect to the PC
   in Virtual Desktop.
2. Start the game **through Fahrenheit**, not from Steam: **double-click `Play.cmd`**, or in a terminal:
   ```
   powershell -ExecutionPolicy Bypass -File .\tools\run-ffx.ps1
   ```
   Steam must be running. When the game closes, the script collects the logs into `logs\` (with a zip of Fahrenheit's
   logs folder for that session: section 7).
   If the game seems frozen, wait a minute before you close it: Fahrenheit may be writing a crash report (section 7).
3. The FFX VR window is already open when the game starts for the first time (**F8** hides and shows it; in the
   headset, the left grip held + the left menu button does the same). Tick **Headset** (top left), and View >
   Starting > **Start in the headset** if you want it on from the next launch.
4. The headset starts in the **seat** view (the game's own camera position, your head free to look around). Press
   **right grip + right stick click** (or **End**) for first person: your hands appear there. With "Start in the
   headset" ticked, the next launch starts in first person.
5. In the headset the F8 menu is a panel in the room. Open or close it from the controllers: hold the **left grip**,
   then press the **left menu button**. Point at it with either controller: the trigger clicks, the stick scrolls;
   squeeze a grip on it to move it. **Bring here** (or Home) puts it in front of you again.

Without a headset, or with Virtual Desktop not connected, the game plays normally on the monitor.

### Virtual Desktop settings

- **Refresh rate: 90 Hz with FFX-60fps at `fps=90`** (recommended; best performance on an RTX 3080 Ti, with the game
  at 2560x1440 and the mod's anti-aliasing at 4x: section 6). Every refresh is then a new
  game frame.
- **Or 120 Hz with `fps=60`.** It works: the mod fills the refreshes between game frames itself, turned with the stick
  ("Extra-smooth stick turning (headset rate)" in F8 > Controls, on by default; the `sr:` lines in `ffxvr_diag.log`
  show what it does). But characters near you can ghost during stick turns while you move. (Older notes said "avoid
  90 Hz": that was for `fps=60` at 90 Hz, where 60 doesn't divide into 90 and the game falls back to 30.)
- **SSW (Synchronous Spacewarp): Disabled**, not "Always" (Auto is not tested with this build).
- **If the frame rate in the headset drops**, open Virtual Desktop's performance overlay. A high **Encoding** latency
  capped it at about 90 frames a second once; changing the encoding settings and restarting the headset fixed it.
- Set the game's **V-Sync off** (the headset paces the frames).
- **Quit through the game's menu**, not by closing the window.
- Play **seated**.

### Controls

The VR controllers act as the gamepad (on by default; "Use the VR controllers as the
gamepad" in F8 > Controls). A normal gamepad works too. Two pictures show everything; they are in this zip's
`docs\img\` folder if your viewer does not show them here.

![The controllers: what every button does](../docs/img/controls.png)

![The chords and gestures the mod adds](../docs/img/controls-chords.png)

| Action | Controllers | Keyboard |
|---|---|---|
| Recentre the view | Hold the **Meta** (system) button | **Home** |
| Turn | Right stick: smooth turning, at the turn speed set in F8 > Controls (there is no snap turning) | Numpad 1 / 3 |
| Change view: first person, third person, diorama | **Right grip + right stick click** | **End** |
| 3D cinema screen on / off (the game's camera on the big screen, in 3D, as in blitzball) | **Right grip + left stick click** | **Delete** |
| 3D cinema screen: nearer / farther; smaller / bigger | Hold a grip and push that hand's stick down / up; hold both grips and move your hands together / apart | |
| Reset the view (third person / diorama) | **Left grip + left stick click** | |
| Battle: look through the next party member | **Left grip + right stick click** | **Insert** |
| The overlay (F8 menu) | Hold the **left grip**, then press the **left menu button** | **F8** |
| Fahrenheit's own settings (not FFX VR's) | | **F7** |
| Battle: switch characters (LB) / one row back in the turn order (RB) | A **quick squeeze** of the left / right grip (in the diorama a held grip still grabs) | |
| Battle: Defend | **Y** | |
| Seat and diorama views: grab the world | Hold a grip and move your hand; both grips also turn, tilt and scale | |
| First person, field: press confirm (A) by reaching | Squeeze a grip and push that hand forward about 10 cm ("tap to press action", F8 > Hands > gestures) | |
| Djose's cloister: take or place a sphere | Squeeze the grip of the hand at the labelled sphere or socket | |
| The F8 menu panel | Point at it; **trigger** clicks, **stick** scrolls; a grip on it moves it, both grips resize it | Mouse |
| Fahrenheit's save / load screen | Left stick, **A** / **B**, grips page the list | |

Leave these alone, they belong to Virtual Desktop: **both stick clicks together** (its overlay) and a **long press or
double tap of the left menu button** (its menu).

**F7 and F8.** **F8** is FFX VR's menu. **F7** opens Fahrenheit's own settings screen (new in Fahrenheit 1.0); FFX VR's
settings are not in it. FFX-60fps uses F7 for its own menu too. With Fahrenheit 1.1.0 the game pauses while the F7
screen is open. Fahrenheit's F7 screen is untested in the headset: use it on the monitor.

**SteamVR controllers (experimental: the Steam Frame confirmed working by a tester; the Valve Index untested, testers welcome).** On a Steam Frame or Valve Index controllers the
Quest buttons above are here:

| Quest button | Steam Frame | Valve Index |
|---|---|---|
| Left menu button (Start; with the left grip: the F8 menu) | **View** button | A **firm press of the left trackpad** |
| X / Y (left) | Left d-pad **down** / **up** (Y also on the d-pad's left and right) | Left **A** / **B** |
| A / B (right) | **A** / **B** (B also on the right X and Y) | Right **A** / **B** |

Other controllers on SteamVR get SteamVR's own remapping of the Quest layout.

### What to expect

- **Field and battles**: first person (your body hidden), third person behind the player, or
  a tabletop **diorama** you can grab and scale with the grips. In battle, first person
  follows whoever is on the field, and the summoner during a summon; the battle diorama is a
  table centred on the fight, and each battle starts from its default view.
- **Your hands**: in first person a pair of gloved hands at the controllers (VR hands, on by default
  for a fresh install; never in battle, menus or movies). In Djose's Cloister of Trials you take and
  place the spheres with them: reach until a label shows, then squeeze the grip. The Destruction
  Sphere and the other cloisters still use the A button.
- **Overdrives**: the buttons work as always. F8 > Overdrives has gestures: Lulu's Fury by drawing
  circles, and Auron's Bushido by cutting each input's target with a blade in either hand ("strike the
  targets", on by default; "Practice targets" lets you try without a battle).
- **Menus, dialogue, the battle command window**: on a panel in front of you.
- **2D screens and movies**: a large flat virtual screen.
- **Blitzball**: a large **stereo 3D screen** showing the game's own camera, with automatic
  depth. "everywhere" in F8 > Movies > 3D cinema screen uses this screen for the whole game. On it,
  subtitles and menus sit a little in front of the picture ("Cinema text" in F8 > View or Movies).

---

## 6. Optional extras

Each extra below says what it does, what you need, how to do it and how to undo it. For the PowerShell commands, open a
terminal in the extracted folder (section "What's in this zip") and prefix each with
`powershell -ExecutionPolicy Bypass -File`.

### Lighter render resolution (2560x1440)

- **What it does:** the game renders at 2560x1440 instead of 4K, much easier on the GPU (the mod does its own
  anti-aliasing). A 2560x1440 game on a 4K desktop used to crash at startup (the game's own Esc menu, when the display
  does not list the size); the mod now patches that at launch, so the desktop can stay at 4K and no custom resolution
  is needed (confirmed on the developer's PC; if it still crashes at the title, see the fallback below).
- **What you need:** nothing; the game closed.
- **How:** `.\tools\game-settings.ps1 -Profile vr -Fps 90` (borderless; it says when the size is not one your display
  lists; `-Fps 90` sets FFX-60fps to 90 for Virtual Desktop at 90 Hz, and `CFG-MENU=0` and `PERF-002=0` in its
  `fps60.ini`, section 3).
- **Undo:** `.\tools\game-settings.ps1 -Profile flat` puts yours back (`CFG-MENU=0` stays: section 3; `PERF-002` goes
  back to what it was).
- **The fallback, if it still crashes at the title**: make the display list 2560x1440 with a custom resolution in NVIDIA
  Control Panel (Display > Change resolution > Customize). The desktop can stay at 4K, or be switched only while the game
  runs. If a driver update removes the custom resolution, add it again (or use CRU, the Custom Resolution Utility, which
  a driver update does not remove). `.\tools\desktop-res.ps1` lists the sizes your display offers; to switch the desktop
  for each run, `.\tools\game-settings.ps1 -Profile vr -Fps 90 -Desktop 2560x1440`, and start the game with
  `.\tools\run-ffx.ps1 -Desktop 2560x1440` (it puts the desktop back when the game closes).

### Your existing saves

- **What it does:** Fahrenheit keeps its own save slots; this copies your normal saves in.
- **What you need:** the game closed. Your Steam saves are not touched.
- **How:** `.\tools\import-steam-saves.ps1` (it never replaces a VR save unless you pass `-Force`).
- **Undo / the other way:** `.\tools\export-save-to-steam.ps1` copies one back.

### The optional target art

- **What it does:** the Bushido targets are plain plates; the separate optional download on the same release page,
  `ffxvr-target-art-{VERSION}.zip`, turns them into textured medallions, and, when the zip has the bar art, gives Lulu's
  Fury a countdown bar above her ring and draws the Swordplay bar near your hand as an ornate one. That Swordplay bar
  exists only with F8 > Overdrives "Tidus: swing for Swordplay" ticked (off by default); then the game's own Swordplay bar
  is hidden while ours is up. With the buttons alone nothing changes for Swordplay.
- **What you need:** that zip.
- **How:**
  1. Extract it into the folder that **contains** `ffx-vr-{VERSION}` (the folder you extracted this zip into), so that
     its files merge into this one. Watch out: Explorer's *Extract All* suggests a new folder named after the zip
     (`...\ffxvr-target-art-{VERSION}\`); remove that last part of the path. Right is: the file
     `ffx-vr-{VERSION}\mod\ffxvr\art\targets\frame.png` (or `...\art\odbar\frame.png`) exists.
  2. Run `Install.cmd` (or `tools\install-mod.ps1`) again. It prints `art\targets\  (N files: the optional target art,
     the Bushido targets)` and `art\odbar\  (N files: the optional target art, the overdrive bar)` for what it found, and
     `(the optional target art, ...: not found, looked in ...)` for what it did not.
- **Undo:** F8 > Overdrives: "Overdrive bar art (local pack)" turns the bar art off, and the line under it says whether it
  loaded; "Target art (local pack)" does the same for the targets.

The art was made by the project owner with AI (the medallions with Google Gemini, upscaled with Upscayl): it is
**AI-generated**, no rights are claimed, and it is free to use (the `ART-NOTICE.txt` in each folder says the same).
The mod works the same without it.

### VR hands, and your own hands

- **What it does:** a pair of hands is drawn at your controllers in first person, fingers following the trigger, grip and
  touch sensors. They are **on by default** for a fresh install (the F8 **Hands** tab's first checkbox, "VR hands: your
  own hands at the controllers"). **hand model** picks the look: our generic glove (the default) or bare hand, or a pack
  you made yourself from a character model you own.
- **What you need for your own:** the model as a Wavefront `.obj` with its `.mtl` and textures beside it (full body, T or
  A pose, Y up), and [Python 3](https://www.python.org/downloads/) with numpy (`winget install Python.Python.3.12`; the
  script says how to add numpy).
- **How:** **drag the `.obj` onto `Make my hands.cmd`** (or double-click it and paste the path), and give the pack a name
  (Enter for `mine`). If the path has an `&` in it, double-click and paste the path instead: Windows cuts a dropped one at
  the `&`. Or in a terminal:

  ```
  powershell -ExecutionPolicy Bypass -File .\tools\import-hands.ps1 "<path to the .obj>" -Name mine
  ```

  It writes the pack into `<game folder>\fahrenheit\state\global\ffxvr\hands\mine\` (FFX VR's folder in Fahrenheit's state
  folder: no install, update or uninstall touches it); in game: F8 > Hands > hand model > **rescan**, then pick it.
  Options for a hand that comes out wrong are listed at the top of `tools\import-hands.ps1` (`-CutRight 0.095`,
  `-FlipLeft`, `-Only right`, ...).
- **Undo:** pick another hand model in F8 > Hands; to remove the pack, delete its folder
  (`<game folder>\fahrenheit\state\global\ffxvr\hands\mine\`; a pack from an older version, not moved yet:
  `<game folder>\fahrenheit\mods\ffxvr\hands\mine\`) with the game closed. Untick the Hands tab's first checkbox to
  turn VR hands off.

**Keep such a pack on your PC; do not share it.** It is made from someone else's model (a game's character, most
likely), so it is marked private, and the installer and the release tools never copy or delete it (`-Uninstall -Purge`
included). `Check setup.cmd` lists the packs of your own it finds, and where.

### 3D movies

- **What it does:** the game's movies (FMVs) play on the virtual screen with real depth, from a depth file per movie that
  **you make on your own PC from your own copy of the game**. Each video is read straight out of the game's archive
  (nothing in the game is changed) and run through an AI depth model (Video-Depth-Anything-Small, Apache-2.0) on your
  graphics card. Any movie without depth plays flat, as before.
- **What you need:** an **NVIDIA GPU with 8 GB of video memory or more** and a current driver; **Python 3.10 to 3.13**
  (`winget install Python.Python.3.12`); **ffmpeg** (`winget install Gyan.FFmpeg`); about **5 GB** of disk for the
  converter's own Python environment (in `%LOCALAPPDATA%\ffxvr\`) plus about **1.5 GB** for the depth (in
  `<game folder>\fahrenheit\state\global\ffxvr\fmvdepth\`; depth from an older version in the mod folder is moved there
  first); about **40 minutes** for all the movies on an RTX 3080 Ti (the first run also downloads about 3 GB: PyTorch,
  the model's code and its weights). The mod must be installed (`Install.cmd`); the game may stay closed.
- **How:** **double-click `Make 3D movies.cmd`**. It lists what it needs and asks: **P** makes a quick preview first (two
  movies and side-by-side check videos in the `fmvdepth\preview\` folder, to see that it works), **Y** makes them
  all (finished movies are kept: run it again to go on after a stop; Ctrl+C stops within a second or so). Then in the game
  tick **F8 > Movies > "Movies in 3D (needs the depth pack)"**: it is **off by default**, also once the depth exists. The
  sliders next to it set how deep and how far it pops out. In a terminal the same is
  `.\tools\convert-fmv-depth.ps1` (`-Preview` for the preview; the other options are listed at the top of the script).
- **Undo:** untick "Movies in 3D". To remove the depth, delete `<game folder>\fahrenheit\state\global\ffxvr\fmvdepth\` (and
  `<game folder>\fahrenheit\mods\ffxvr\fmvdepth\` if an older version's is still there); to
  remove the converter's environment, delete the `fmvdepth-*` folders in `%LOCALAPPDATA%\ffxvr\`.

**The depth is made from Square Enix's videos: it stays on your PC. Never share or upload it, or the preview videos.**
The folder holds `PRIVATE-do-not-share.txt`; the installer never deletes it (not even `-Uninstall -Purge`) and the release
tools never package it. `Check setup.cmd` says how many movies have depth.

### Later, if you like: HD textures (not recommended)

- **What it does:** the [Re-Remastered texture pack](https://www.nexusmods.com/finalfantasyxx2hdremaster/mods/244)
  replaces the game's textures with sharper ones; it works with FFX VR.
- **Read this first:** it caused performance problems in VR on the developer's PC (an RTX 3080 Ti): it is **not
  recommended unless your hardware is stronger than that.** The Medium (2.5x) pack is about **18 GB** of loose files once
  installed, on top of the downloaded archive, which is a big download itself (`-Compress` turns on NTFS compression for
  the pack's folder, which roughly halves the installed size). It is not needed, and best left until everything else
  works: it is one more thing to rule out when something goes wrong.
- **What you need:** the pack, downloaded yourself, and [7-Zip](https://www.7-zip.org/) installed. **Don't** install the
  External File Loader that comes with it; Fahrenheit serves the files instead.
- **How:** `powershell -ExecutionPolicy Bypass -File .\tools\install-texture-pack.ps1 -Archive "<path to the .7z>" -Compress`
- **Undo:** the same command with `-Uninstall` removes it (do that if performance suffers).

---

## 7. When something goes wrong

**First, double-click `Check setup.cmd`.** It checks everything below that can be checked from the PC, says what to
fix, and saves its output in `logs\setup-check-*.txt` for a bug report. It changes nothing.

| Symptom | Try |
|---|---|
| Double-clicking a `.ps1` file opens Notepad | That is Windows' default. Double-click the `.cmd` files instead (`Install.cmd`, `Play.cmd`, `Check setup.cmd`). |
| "Windows protected your PC" when you double-click a `.cmd` file | SmartScreen, because the files are not code-signed: **More info** > **Run anyway**. To avoid it, unblock the zip before extracting it (right-click > *Properties* > **Unblock**). |
| The game closes at a white window right after starting | Most likely FFX-60fps's CFG-MENU row (section 3): set `CFG-MENU=0` under `[rows]` in `fps60.ini` in the game folder, or run `Install.cmd`, which offers to. If it still closes, move `fps60_ffx.dll` and `dbghelp.dll` out of the game folder and try without FFX-60fps. `Check setup.cmd` checks the CFG-MENU line, reads the last run's log and says so when the crash was in FFX-60fps. |
| The VR controllers or the keyboard do nothing in the headset | Close the F8 menu (F8, or left grip + left menu button) and try again: in 0.1.0-alpha.2 and earlier, the menu holding the focus kept every input away from the game. Run `Check setup.cmd`: a "Game controller ... not XInput" WARN line names a controller the game may read instead of the VR controllers (a PlayStation or Nintendo pad without Steam Input, vJoy, a SpaceMouse, a button box). FFX VR now puts the VR controllers first; if they still do not work, unplug or disable that device for a test. F8 > Developer > Logging & status > Headset and controllers shows "game pad slot 0" (the device the game reads). Send `ffxvr_diag.log` (its `xipad:`, `input:` and `imgui:` lines) with the report. |
| The game starts flat, nothing in the headset | Was Virtual Desktop connected *before* launch? Is **Headset** ticked in the F8 overlay? Does `Check setup.cmd` show VDXR as the 32-bit OpenXR runtime? |
| Fahrenheit doesn't start at all | Not as administrator: Fahrenheit does not work elevated. If `FFX.exe` (or `fhstage0.exe` in `fahrenheit\bin`) shows a small shield on its icon, right-click it > *Properties* > *Compatibility* and untick **Run this program as an administrator** (`Check setup.cmd` says when it is set). Is Fahrenheit release {FAHRENHEIT_RELEASE} installed in the right place (section 2; `Check setup.cmd` shows the version and the place it found)? Are the .NET 11 x86 runtime and the Visual C++ Redistributable x86 there (section 1)? Check `logs\run-*.txt`. |
| No F8 overlay | The mod didn't load: run `Check setup.cmd` (the .NET 11 x86 runtime, the Visual C++ Redistributable x86, the load order, the "Hooks" line), then `Install.cmd` again. If RivaTuner (RTSS, also MSI Afterburner's overlay) or Special K is running, close it and try again. |
| RivaTuner (RTSS, also MSI Afterburner's overlay) is running: no F7 screen, no save or load screen, no F8 window | Fahrenheit needs one RivaTuner setting: *Setup* > *General* > *Compatibility properties* > **Use Microsoft Detours API hooking**, on. Without it Fahrenheit's screens do not show. Still wrong? Close RivaTuner and try again. |
| Special K is running | Turn its crash handler off for the game (`UseCrashHandler`, in SKIF or the game's Special K settings), as Fahrenheit asks. Even so, Fahrenheit may write crash logs for errors that are not crashes while Special K runs: say that you use it in a bug report. Use the current Special K, not the old UnX mod for this game (no longer supported). |
| FFX VR is gone after using Fahrenheit's mod manager | The manager wrote the load order without `ffxvr` (it was open while you installed). Close it and run `Install.cmd` again. Next time, after an install choose *Mods > Refresh Installed Mods* in the manager before you press Play. |
| The game freezes for up to a minute, then goes on or closes | Fahrenheit is writing a crash report (below). Wait for it. |
| Fahrenheit's launcher (`fhstart.exe`) shows an error box | It needs the x64 .NET 11 runtime and the x64 Visual C++ Redistributable (section 1). `Play.cmd` does not need them. |
| Black for a few seconds at some scene changes | The headset should now keep showing the last picture (head-tracked) while the game loads. If it still goes black, send the logs: the `sr:` lines in `ffxvr_diag.log` say why. |
| Ghosting when turning with the stick | At 120 Hz with `fps=60`, characters near you can ghost during stick turns while you move: the refreshes between game frames are turned, not moved. **90 Hz with `fps=90`** (section 5) has none. Otherwise: is "Extra-smooth stick turning (headset rate)" ticked in F8 > Controls > Turning, and SSW Disabled? If the game drops below its rate, see "Lighter render resolution" (section 6) and Virtual Desktop's performance overlay (section 5). |
| Blurry, or a lower resolution than usual | The F8 overlay says "Game renders at ..., below the headset's per-eye ..." when this is the cause. Two ways to get there: (1) the monitor was off or asleep when the game started: in fullscreen the game then only got Virtual Desktop's virtual display, often 1920x1080. Keep the monitor on when you start the game, raise the virtual display's resolution in the Virtual Desktop Streamer if your version offers it, or use a 4K HDMI/DisplayPort dummy plug. (2) The game's own resolution is set lower than the headset's per-eye size (for example 2560x1440 from `game-settings.ps1 -Profile vr` with a high Virtual Desktop quality preset): raise it with `game-settings.ps1 -Width 3200 -Height 1800` (with the desktop at that size first), or lower the quality preset. |
| Everything broke after a Steam update | A game patch moves the addresses Fahrenheit hooks. Wait for a Fahrenheit (and maybe FFX VR) update. |

**Testing this alpha?** `TESTING.md` in this folder says what to try and what to send back.

**Bug reports:** open an issue at the [FFX VR repository](https://github.com/mrpapa987/ffx-vr/issues)
(never on Fahrenheit's or FFX-60fps's pages), with:

- the output of `Check setup.cmd` (`logs\setup-check-*.txt`);
- **the zip of that session's logs folder.** Fahrenheit 1.0 gives every game session a folder of its own under
  `<game folder>\fahrenheit\logs\`, named after the date and time the session started (in UTC, e.g.
  `20261220_134501`). It holds Fahrenheit's logs, the FFX VR module's log (`FFXVR.FFXVRModule.log`) and FFX VR's own
  `ffxvr_diag.log`. `Play.cmd` zips it for you when the game closes: `logs\run-<date>-<time>-fahrenheit-logs-<session>.zip`.
  Started another way? Zip that session's folder yourself (right-click > *Send to* > *Compressed (zipped) folder*);
- the newest `logs\run-*.txt` and the `logs\run-*-gamelogs` folder next to it (zipped);
- if the game crashed or froze: Fahrenheit's crash log (below);
- what you saw, and the FFX VR version ({VERSION}; also at the top of the F8 overlay).

**Fahrenheit's crash logs.** Fahrenheit 1.0 writes a crash log and a crash dump into `<game folder>\fahrenheit\crash\`
(two files named after the time, `.log` and `.dmp`).

- It writes them when the game crashes. It also writes them for an error that the game or a driver went on to handle.
  So **a crash log can be there although nothing crashed**.
- While it writes them the game can look frozen for 20 to 60 seconds. Let it finish.
- `Play.cmd` copies the `.log` files of that run into the `logs\run-*-gamelogs` folder, and says so. It never copies a
  `.dmp`.
- **They contain your Windows user name** (in folder paths). Look at a `.log` before you post it publicly. **Send a `.dmp`
  only privately**, and only when you are asked for it: it holds much more of your PC's memory.
- `Check setup.cmd` names the newest one.

FFX VR installs no crash handler of its own: Fahrenheit's crash logs and its session logs folder are what a report needs.

The mod logs little by default: `ffxvr_diag.log`, in that session's folder under `<game folder>\fahrenheit\logs\`
(events and errors, at most 4 MB a session; Fahrenheit keeps every session's folder until you delete it). If you are
asked for more detail, with the game closed, turn on the verbose log (it only logs more; nothing else
changes):

```
powershell -ExecutionPolicy Bypass -File .\tools\set-logging.ps1 -Profile Verbose
```

then play until the problem shows, send the logs, and switch back (the verbose log grows up to 64 MB a
session):

```
powershell -ExecutionPolicy Bypass -File .\tools\set-logging.ps1 -Profile Release
```

---

FFX VR is MIT-licensed; see `LICENSE`. The bundled OpenXR loader is Apache-2.0; see
`THIRD-PARTY-NOTICES`, which also credits the projects FFX VR builds on.
