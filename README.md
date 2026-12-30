# FFX VR

**Play FINAL FANTASY X HD Remaster (PC, Steam) in VR** on a Quest 3 through Virtual Desktop. An
unofficial fan mod, built on the [Fahrenheit](https://github.com/fahrenheit-crew/fahrenheit) mod
framework.

> **Status: alpha (0.3.0-alpha.1, for Fahrenheit 1.1.0 or 1.0.x).** Playable on the developer's setup (Quest 3, Virtual Desktop,
> RTX 3080 Ti), the only one it is tested on; a tester has also played it on a Steam Frame over SteamVR. Expect rough
> edges, and please report what you find.

<!-- SCREENSHOTS / CLIP (to do before the release): a short clip, or 3-4 screenshots (first person in
     Besaid, a tabletop battle, the UI panel, the blitzball screen), e.g. in docs/media/. -->

## What it does

Each part of the game gets the viewpoint that suits it, instead of one VR camera forced onto all of them:

| In the game | In the headset |
| --- | --- |
| Field | First person (your body hidden), third person behind the player, or a tabletop **diorama** you can grab and scale; free head look |
| Battles | The same three views; first person follows whoever is on the field (and the summoner during a summon); the diorama is a table centred on the fight |
| Menus, dialogue, the battle command window | A UI panel in front of you that comes closer when the scene does (its height and tilt are yours to set) |
| 2D screens, pre-rendered movies, the save screen | A large flat virtual screen |
| Blitzball | A large stereo 3D screen showing the game's own camera, with automatic depth |
| Cutscenes and battles, when you want it | The same 3D cinema screen at the press of a chord: hold it to move or resize it, with your hands in front of it (outside battles) and the subtitles just in front of the picture |

The VR controllers act as the gamepad (with rumble), the stick turns smoothly at the headset's
refresh rate, and the game's own battle cursors are drawn in 3D over their targets.
Your hands are drawn at the controllers in first person (VR hands, on by default). Taking and placing the Cloister of
Trials spheres with your hands is in progress: so far it is tested only in Djose's cloister (the other cloisters use the
A button, as in the flat game).
In a first-person battle the character you look through holds his own weapon in your right hand (F8 > Battle >
Weapons, on by default).
Overdrives can be played with gestures (F8 > Overdrives): Lulu's Fury by drawing circles, Auron's Bushido by cutting
targets with a blade in each hand ("strike the targets", on by default), and Tidus's Swordplay by swinging (off by
default); with those gestures on and the weapon in your hand, Tidus and Auron keep their real sword through the
overdrive.

### Optional features

These take a little tinkering, but they are worth trying for the small effort. The release zip's README
([packaging/README-zip.md](packaging/README-zip.md), section 6) has the steps for each, and how to undo it.

- **Your own hands.** Drag a character model `.obj` you own onto `Make my hands.cmd`, and the hands in the headset
  become that character's (see [VR hands and your own hands](#vr-hands-and-your-own-hands)). You need **Python 3** (3.8
  or newer) with **numpy**; the tool says how to install them. The pack stays private, on your PC.
- **3D movies.** `Make 3D movies.cmd` makes depth for the game's pre-rendered movies on your PC, from your copy (about 40
  minutes, once); then turn on F8 > Movies > "Movies in 3D". You need an **NVIDIA GPU with 8 GB** of video memory or
  more and a current driver, **Python 3.10 to 3.13** and **ffmpeg** (`winget install Gyan.FFmpeg`); the tool says how to
  install them. Its first run downloads about 3 GB into `%LOCALAPPDATA%\ffxvr\`, and it needs about 6.5 GB of disk in
  all. The depth stays private, in `<game>\fahrenheit\state\global\ffxvr\fmvdepth\`
  ([docs/setup.md](docs/setup.md), "FMV depth").
- **The target and overdrive art.** A separate download, `ffxvr-target-art-<version>.zip` (AI-generated art), turns the
  Bushido targets and the overdrive bar into textured art. Extract it over the release folder and run `Install.cmd`
  again.
- **The [Re-Remastered](https://www.nexusmods.com/finalfantasyxx2hdremaster/mods/244) HD texture pack.** Sharper
  textures for the whole game. It is heavy: it caused performance problems in VR on the developer's RTX 3080 Ti, so try
  it only with a stronger GPU, after everything else works. It needs [7-Zip](https://www.7-zip.org/) and a lot of disk:
  the Medium (2.5x) pack is about 18 GB of loose files once installed (`-Compress` roughly halves that), on top of the
  downloaded archive.

The zip's README also covers bringing in **your existing saves** (`tools\import-steam-saves.ps1`) and **a lighter
resolution** (`tools\game-settings.ps1 -Profile vr`).

![The controllers: what every button does](docs/img/controls.png)

The chords and gestures the mod adds are on a second picture, under [Controls](#controls).

## Requirements

What you need to **play** from a release zip. To build FFX VR yourself, see
[Building from source](#building-from-source) near the end.

### To play (the release zip)

The release zip holds FFX VR ready-built: nothing is compiled on your PC.

- **Windows** (the developer's PC runs Windows 11) and **Steam**, running when you play.
- **FINAL FANTASY X/X-2 HD Remaster** on Steam, the current version (after the 1 October 2026 patch).
- **[Fahrenheit 1.1.0](https://github.com/fahrenheit-crew/fahrenheit/releases/tag/v1.1.0)**, the mod loader: the
  official release zip for Windows, `fahrenheit_release_windows_v1.1.0.zip` (its release page also has a Linux zip: not
  that one). Fahrenheit 1.0.x also works: 1.1.0 is recommended, not required. FFX VR 0.2.0 and later need Fahrenheit
  1.0.x or 1.1.x; the older alpha releases of Fahrenheit do not work with them. It is a separate project: you install
  it yourself (Install, step 1).
- **.NET 11 runtime**: **x86 (32-bit) is required** (the game is 32-bit); x64 is recommended (only Fahrenheit's own
  launcher and mod manager need it).
- **Visual C++ Redistributable**, version 14.52.37029 or later: x86 required, x64 recommended, as for .NET.
- The release's **`Install.cmd` checks both and offers to install what is missing** (from Microsoft, through winget; it
  asks first). Or yourself: `winget install --id Microsoft.DotNet.Runtime.11 --architecture x86 -e --source winget` (and
  the same with `x64`), `winget install --id Microsoft.VCRedist.2015+.x86 -e --source winget` (and
  `Microsoft.VCRedist.2015+.x64`).
- **A headset with a 32-bit OpenXR runtime.** Tested: a **Meta Quest 3** with
  **[Virtual Desktop](https://www.vrdesktop.net/)** and its **VDXR** OpenXR runtime (chosen in the Virtual Desktop
  Streamer on the PC), the only setup the developer tests.
  **SteamVR** is experimental: the **Steam Frame** has been confirmed working by a tester; the Valve Index controllers'
  binding is untested (testers welcome). Other Quest headsets may work but are untested.
- **Virtual Desktop settings:** **SSW (Synchronous Spacewarp): Disabled**; refresh rate: see "Recommended settings"
  below. **In the game's settings: V-Sync off** (the headset paces the frames).
- A GPU that renders the game twice per frame comfortably (tested on an RTX 3080 Ti).
- Optional, recommended: **[FFX-60fps](https://github.com/peternguyenst/FFX-60fps)** at 90 (or 60) fps (smoother
  motion; without it the game runs at 30). Use its latest release, and **set `CFG-MENU=0` in the `[rows]` section of
  `fps60.ini`** in the game folder (`Install.cmd` offers to do it): with CFG-MENU on (its default), its rows in the game's
  Config page start too early under Fahrenheit and the game closes at a white window at startup. You lose only those
  rows; its settings stay in `fps60.ini`. Tested with FFX-60fps 0.13 and `CFG-MENU=0` on the developer's setup (thanks
  to the tester on [issue #3](https://github.com/mrpapa987/ffx-vr/issues/3), whose finding led to the cause). Set
  **`PERF-002=0`** there too (`Install.cmd` offers both in one question): with it on (its default), FFX-60fps takes the
  headset's frame pacing for a slow PC and steps the frame rate down (90 to 60), mostly in battles.
  `Check setup.cmd` checks both lines. Details: the zip's README, section 3.
- Optional features (your own hands, 3D movies, the target art, the HD texture pack) have needs of their own: see
  [Optional features](#optional-features).
- **Not needed to play:** the .NET SDK, Visual Studio or its Build Tools, git, or anything else listed under
  [Building from source](#building-from-source).

### Recommended settings (RTX 3080 Ti, 23 Nov 2026)

Tested on the developer's RTX 3080 Ti:

- **The game at 2560x1440.** With the game closed: `powershell -ExecutionPolicy Bypass -File .\tools\game-settings.ps1 -Profile vr -Fps 90`
  (`-Profile flat` puts your settings back). That size on a 4K desktop used to crash at startup; the mod now patches
  that at launch (res-fix), so the desktop can stay at 4K (confirmed on the developer's PC: a 4K desktop, the game at
  2560x1440, a size the display does not list). If it still
  crashes at the title, the fallback (a custom resolution, or `-Desktop 2560x1440`) is in the zip's README, section 6,
  "Lighter render resolution", and [docs/setup.md](docs/setup.md), "When the custom resolution does not stay".
- **Virtual Desktop at 90 Hz**, SSW Disabled, and **FFX-60fps at `fps=90`**: every refresh is a new game frame.
- **The game's V-Sync off**, and the mod's **anti-aliasing 4x** (F8 > View > Graphics & performance).

The alternative is **120 Hz with `fps=60`**. It works: the mod fills every other refresh with the last frame turned by
the stick. But characters near you can ghost during stick turns while you move. (`fps=60` at 90 Hz is the one to avoid:
60 does not divide into 90, and the game falls back to 30.)

If the frame rate in the headset drops, open Virtual Desktop's performance overlay. On 22 Nov a high **Encoding**
latency capped it at about 90 frames a second at 120 Hz; changing the encoding settings and restarting the headset
fixed it.

## Install

To build from source instead, see [Building from source](#building-from-source). To play, download the latest
`ffx-vr-<version>.zip` from the [Releases page](https://github.com/mrpapa987/ffx-vr/releases). Before extracting it,
right-click it > *Properties* and tick **Unblock** (then Windows does not warn about every file). Extract it
(right-click > *Extract All*) **outside** the game folder, and follow the `README.md` inside. In short:

1. Install Fahrenheit 1.1.0 into `<game folder>\fahrenheit\`: extract `fahrenheit_release_windows_v1.1.0.zip` so
   that its `bin` folder becomes `fahrenheit\bin` (`<game folder>\fahrenheit\bin\fhstage0.exe`; the `mods` folder
   doesn't exist until the installer makes it).
2. Optionally install FFX-60fps (its latest release) per its own README, with `fps=90` for Virtual Desktop at 90 Hz
   (the recommended setup below) or `fps=60` for 120 Hz, and `CFG-MENU=0` and `PERF-002=0` under `[rows]` in its
   `fps60.ini` (see Requirements; `Install.cmd` in the next step offers to set them).
3. In the extracted folder, **double-click `Install.cmd`** (not as administrator) and read what it says. It checks
   Fahrenheit, the .NET 11 runtime, the Visual C++ Redistributable, the 32-bit OpenXR runtime and FFX-60fps. It offers
   to install a missing .NET or Visual C++ part (it asks first). It installs nothing while Fahrenheit or one of the x86
   parts is missing. Then it copies the mod into `<game folder>\fahrenheit\mods\ffxvr\`, adds `ffxvr` to Fahrenheit's
   load order and ends with a PASS / WARN / FAIL list of your setup.
4. Start the game through Fahrenheit: **double-click `Play.cmd`**.

**Updating from FFX VR 0.2.0-alpha.1 or 0.2.0-alpha.2:** close the game, extract the new zip and double-click its
`Install.cmd`. Your Fahrenheit 1.0.0 keeps working. (From 0.2.0-alpha.1, your own hand packs and 3D movie data move into
Fahrenheit's state folder by themselves at the first start: "Your own data", below.)

**Updating Fahrenheit 1.0.0 to 1.1.0 (optional, recommended).** Your saves, settings and mods are kept (they are in the
folders next to `bin`). `Install.cmd` and `Check setup.cmd` show these steps too while you are on 1.0.x.

1. Close the game. Delete the folder `<game folder>\fahrenheit\bin` (only `bin`).
2. Extract `fahrenheit_release_windows_v1.1.0.zip` into `<game folder>\fahrenheit\`, so that its `bin` folder becomes
   `<game folder>\fahrenheit\bin`.
3. Double-click FFX VR's `Install.cmd` again, then `Check setup.cmd` (its Version line: a release FFX VR is tested with),
   then `Play.cmd`.

**Updating from FFX VR 0.1.0-alpha.2 or older (Fahrenheit 1.0.0-alpha12).** FFX VR 0.2.0 and later need Fahrenheit 1.0.x
or 1.1.x, so update both together: FFX VR 0.1 does not work on Fahrenheit 1.x, nor FFX VR 0.2 and later on the old
Fahrenheit. Your saves, settings and other mods are kept.

1. Close the game. Delete the folder `<game folder>\fahrenheit\bin` (only `bin`).
2. Extract `fahrenheit_release_windows_v1.1.0.zip` into `<game folder>\fahrenheit\`, so that its `bin` folder becomes
   `<game folder>\fahrenheit\bin`.
3. Extract the new FFX VR zip and double-click its `Install.cmd`. It offers to install what Fahrenheit needs (the
   .NET 11 runtime and the Visual C++ Redistributable; it asks first).
4. Double-click `Check setup.cmd` (no FAIL lines), then `Play.cmd`.

Your settings move by themselves at the first start (from `ffxvr.ini` into Fahrenheit's state folder: "Settings", below).

**F7 and F8.** F8 is FFX VR's menu. F7 opens Fahrenheit's own settings screen (FFX-60fps uses F7 too); with
Fahrenheit 1.1.0 the game pauses while that screen is open.

**Fahrenheit's mod manager** (new in Fahrenheit 1.0, opened by its `fhstart.exe`) works with FFX VR too, though it
is not fully tested with it yet. FFX VR's own `Install.cmd`, `Check setup.cmd` and `Play.cmd` have been in use for a
while and are the tested way; they add what the manager does not do for this mod: `Install.cmd` checks and offers the
.NET 11 and Visual C++ x86 runtimes and checks the Fahrenheit version and the OpenXR runtime, and `Play.cmd` starts the
game exactly as the manager's Play does (Fahrenheit's stage 0, `fhstage0.exe`, from `fahrenheit\bin` with the game's
full path) and then collects and zips the logs for a bug report.

To use the manager, each release has **`ffxvr.zip`**: the mod folder alone, in the layout the manager installs
(*Mods > Install Mod*, pick the zip; or pick `mod\ffxvr\ffxvr.manifest.json` in the extracted release folder). The
tools are not in that zip, so take the main zip as well and run its `Check setup.cmd` once (it only reads). Start the
game from the manager or with `Play.cmd`: FFX VR loads the same way. Two things to know:

- After installing with `Install.cmd` while the manager is (or was left) open, choose *Mods > Refresh Installed Mods*
  before you press Play: on Play the manager writes the load order from the list it last read, and leaves out a mod it
  has not seen. `Install.cmd` itself does not run while the manager is open.
- Games started from the manager do not get their logs collected for you: for a bug report, zip the session's folder
  under `<game folder>\fahrenheit\logs\` yourself.

Feedback on using FFX VR through the manager is welcome.

**Crash logs.** Fahrenheit 1.0 writes `<game folder>\fahrenheit\crash\*.log` and `*.dmp`. One can appear without a
crash. They contain your Windows user name: look at a `.log` before you post it publicly, and send a `.dmp` only
privately. The zip's `README.md` (section 7) says more.

Don't double-click the `.ps1` files: they open in Notepad. In a terminal in that folder, the same steps are
`powershell -ExecutionPolicy Bypass -File .\tools\install-mod.ps1` and `... .\tools\run-ffx.ps1`.
**Something's wrong? Double-click `Check setup.cmd` and send its output** with your bug report.

Uninstall with `install-mod.ps1 -Uninstall` (add `-Purge` to delete the rest of the mod folder too: old logs, captures,
the optional art; the logs are in Fahrenheit's `logs\` folder, one folder a session, which Fahrenheit leaves for you to
delete).

**Settings** are changed in the F8 menu. Since 0.2.0-alpha.1 they are kept in Fahrenheit's state folder,
`<game folder>\fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule` (a text file; FFX VR moves an old `ffxvr.ini` there at its
first start and renames the old file to `ffxvr.ini.migrated`). Updating, reinstalling and uninstalling keep that file. To
start again from the defaults, delete or rename it with the game closed; edit it by hand only with the game closed.

**Your own data** is in the same folder since 0.2.0-alpha.2: your own hand packs in `<game folder>\fahrenheit\state\global\ffxvr\hands\`
and the 3D movie data in `<game folder>\fahrenheit\state\global\ffxvr\fmvdepth\`, not in the mod folder (FFX VR moves them
there from the mod folder at its first start: renamed, nothing deleted). No FFX VR tool deletes them, `-Uninstall -Purge`
included. **To keep your settings, hands and 3D movie data, copy `<game folder>\fahrenheit\state\global\ffxvr\`** somewhere safe.

The files are not code-signed: Windows SmartScreen may show "Windows protected your PC" when you double-click a `.cmd`
file (click **More info**, then **Run anyway**; unblocking the zip first avoids it), and an antivirus may ask about the
DLLs.

## First run

- **Connect Virtual Desktop to the PC before starting the game.** Without a headset (or with Virtual
  Desktop not running) the game plays normally on the monitor.
- **Your saves:** Fahrenheit keeps its own save set; `tools\import-steam-saves.ps1` copies your normal saves in.
- The FFX VR window is open when the game first starts (**F8** hides and shows it). Tick **Headset** (top left), and
  View > Starting > **Start in the headset** to go straight into the headset from the next launch.
- The headset starts in the **seat** view (the game's own camera position, your head free to look around). Press
  **right grip + right stick click** (or **End**) for first person: your hands appear there.
- **Recentre**: hold the Meta button, or press **Home**.
- **Change view** (first person, third person, diorama): **right grip + right stick click**, or **End**.
- **3D cinema screen** (the game's own camera on the big screen, in 3D, as in blitzball; handy in cutscenes): **right
  grip + left stick click**, or **Delete**; the same again goes back to your view. On it, hold a grip and push that hand's
  stick up / down to move the screen farther / nearer, or hold both grips and move your hands apart / together to make it
  bigger / smaller; your hands show in front of it. Its depth (up to 6) is in F8 > View, next to its switch, and so is
  "Cinema text": subtitles and menus sit on the screen a little in front of the picture (or on the floating panel).
- **Reset the view** (third person, diorama): **left grip + left stick click**.
- **In battle, look through the next party member**: **left grip + right stick click**, or **Insert**.
- **Turn**: right stick, smooth (the speed is in F8 > Controls > Turning); there is no snap turn.
- **The F8 menu in the headset** is a panel in the room: hold the **left grip**, then press the **left menu button** to
  open or close it; point at it with either controller (trigger clicks, stick scrolls); squeeze a grip on it to move it.
- **VR hands are on** for a fresh install (our generic dark glove; F8 > Hands). They were off by default before
  0.1.0-alpha.1, and an update keeps your settings: if they are off, tick F8 > Hands > "VR hands: your own hands at the
  controllers" yourself.
- Play seated, and quit through the game's menu rather than by closing the window.

## Controls

The VR controllers act as the gamepad ("Use the VR controllers as the gamepad" in F8 > Controls, on by default); a
normal gamepad works too. The first picture (above) shows every button; this one shows the chords and gestures the mod
adds. Both are in the release zip, and as `.svg` in [docs/img](docs/img).

![The chords and gestures the mod adds](docs/img/controls-chords.png)

| Action | Controllers | Keyboard |
|---|---|---|
| Recentre the view | Hold the **Meta** (system) button | **Home** |
| Turn | Right stick, smooth | Numpad 1 / 3 |
| Change view: first person, third person, diorama | **Right grip + right stick click** | **End** |
| 3D cinema screen on / off (the game's camera on the big screen, in 3D, as in blitzball) | **Right grip + left stick click** | **Delete** |
| 3D cinema screen: nearer / farther; smaller / bigger | Hold a grip and push that hand's stick down / up; hold both grips and move your hands together / apart | |
| Reset the view (third person / diorama) | **Left grip + left stick click** | |
| Battle: look through the next party member | **Left grip + right stick click** | **Insert** |
| Open or close the F8 menu | Hold the **left grip**, then press the **left menu button** | **F8** |
| Battle: switch characters (LB) / one row back in the turn order (RB) | A **quick squeeze** of the left / right grip | |
| Battle: Defend | **Y** | |
| Seat and diorama views: grab the world | Hold a grip and move; both grips also turn, tilt and scale | |
| First person, field: press confirm (A) by reaching ("tap to press action") | Squeeze a grip and push that hand forward about 10 cm | |
| Djose's cloister: take or place a sphere | Squeeze the grip of the hand at the labelled sphere or socket | |
| The F8 menu panel | Point at it; **trigger** clicks, **stick** scrolls; a grip on it moves it, both grips resize it | Mouse |

Leave these alone, they belong to Virtual Desktop: **both stick clicks together** (its overlay) and a **long press or
double tap of the left menu button** (its menu). The full reference is in [docs/setup.md](docs/setup.md), "Controls".

**SteamVR controllers (experimental: the Steam Frame confirmed working by a tester; the Valve Index untested, testers welcome).** On a Steam Frame or Valve Index controllers the
Quest buttons above are here:

| Quest button | Steam Frame | Valve Index |
|---|---|---|
| Left menu button (Start; with the left grip: the F8 menu) | **View** button | A **firm press of the left trackpad** |
| X / Y (left) | Left d-pad **down** / **up** (Y also on the d-pad's left and right) | Left **A** / **B** |
| A / B (right) | **A** / **B** (B also on the right X and Y) | Right **A** / **B** |

Other controllers on SteamVR get SteamVR's own remapping of the Quest layout.

## VR hands and your own hands

A pair of hands is drawn at your controllers in first person (and, if you tick them in the F8 **Hands** tab, in the
diorama, third person and the seat view; never in battle, menus or movies). The fingers follow the trigger, the grip
and the touch sensors. **VR hands are on by default** for a fresh install, showing our generic dark glove; the tab's
first checkbox, "VR hands: your own hands at the controllers", turns them off.
Without a headset or controllers nothing is drawn.

**Cloister of Trials spheres with your hands (Djose only so far)** (F8 > Hands > "Grab spheres with your hands (Cloisters
of Trials)", on): in first person, a label names the sphere or socket your hand comes near ("Take ...", "Insert ...";
"Step closer" means move nearer first). Squeeze that hand's grip and the sphere is taken or placed, with no prompt to
answer. The sphere you carry sits in your palm ("Carried sphere in your hand", and "Sphere straight to and from your
hand" for the moments in between), and "Fast sphere grab" lets the game's own take / place animation pass quickly (its
"speed" slider: x6 by default, 1 = off). The A button works as always, and is still what the Destruction Sphere and the
other cloisters need.

**Tap to press action** (F8 > Hands > gestures, on with VR hands): **squeeze the grip and push your hand forward about a
hand's width (10 cm) toward what you're facing**: it presses confirm (A: talk, examine, open) with a short tick on that
controller. The grip is what arms it: a reach with the grip squeezed presses too, so let go of the grip when you don't mean
it (tick **require a pointing finger** to also need the index off the trigger). Only in first person in the field: never in
battle, a menu, the sphere grid, the save screen, a movie or blitzball, never with a choice box (Yes / No) up or while
the game has taken control of the character (cutscenes, dialogue), while you turn with the stick or move your head fast,
and not while a text box is up unless you tick **also advance dialogue** (then a tap advances a line once it is fully
shown, never while it is still typing, never a choice). **tap sensitivity** sets the distance
(2.0: 5 cm, 0.5: 20 cm); with Developer ticked, F8 shows "armed" and how far you have pushed. The grips are also LB / RB to the game; tick
**don't pass the grip to the game while a tap can fire** if that ever gets in the way: a grip squeezed where a tap can
fire is then held back from the game until you let go (in battle and menus the grips work as before).

**hand model** lists every pack: the two that ship with the mod (our own generic hand, MIT: a dark glove and a bare hand,
in the mod folder's `hands\`) and any you make yourself (in `<game>\fahrenheit\state\global\ffxvr\hands\`, Fahrenheit's state
folder; a pack of yours with the same name as one in the mod folder wins). **rescan** reads the folders again after you
add one.

**Your own hands, from a model you own.** `tools\import-hands.ps1` turns a character model you have (a Wavefront `.obj`
with its `.mtl` and textures beside it: a full body in a T or A pose, Y up) into a hand pack: it finds both hands, cuts
them at the wrist or cuff, rigs the fingers and carries the textures over. It needs Python 3 and numpy (it tells you how
to install numpy if it is missing). In the release folder, **drag the `.obj` onto `Make my hands.cmd`** (if its path has an
`&` in it, double-click the launcher and paste the path instead); in a terminal:

```
powershell -ExecutionPolicy Bypass -File .\tools\import-hands.ps1 "D:\models\My Character.obj" -Name mine
```

It writes `<game>\fahrenheit\state\global\ffxvr\hands\mine\` (before 0.2.0-alpha.2: the mod folder's `hands\mine\`, which
FFX VR moves there at its next start). In game: F8 > Hands > hand model > **rescan**, pick it.
If a hand looks wrong: `-CutRight 0.095` / `-CutLeft` move the wrist cut, `-FlipRight` / `-FlipLeft` swap a palm and
back, `-Only right` mirrors one hand, `-Tip "x,y,z"` picks a hand by hand, `-DebugImages` shows what it found,
`-Preview preview.png` renders the poses into the pack folder (the script's header lists everything). A pack made
before 3 Nov 2026 (hands-tap) may show a gap between two fingers in a fist: run the importer again (it now places the
knuckles evenly). Both hands are
made 0.19 m from wrist to middle fingertip (`-HandLength`; `-KeepProportions` keeps the model's own wrists). `hand.json` in the pack folder holds the per-pack fit (`wrist_offset_m`,
`wrist_rotation_deg`, `scale`, `tint`, `rest_curl`; see `src/managed/hand_pack.cs`).

**A pack made from a model stays on your PC: do not share it.** Most character models, a game's above all, are someone
else's copyright. The importer marks every pack it makes as private (`"private": true` and a
`PRIVATE-do-not-share.txt`), refuses to write into a git checkout, and FFX VR's tools never copy, package or upload such
a pack (no install, update or uninstall touches it, `-Purge` included). FFX VR itself ships no game data.

## Testing this alpha

[docs/tester-checklist.md](docs/tester-checklist.md) (`TESTING.md` in the zip) says what to try in about an hour, what
"right" looks like, and exactly what to send back.

## Reporting bugs

Please report problems **here, in this repository's [Issues](https://github.com/mrpapa987/ffx-vr/issues)**,
never to the Fahrenheit or FFX-60fps projects: they are not responsible for this mod.

1. Start the game with `Play.cmd` (`tools\run-ffx.ps1`); when it closes, it collects the logs into the `logs\`
   folder next to `tools\`, and zips **Fahrenheit's logs folder of that session**.
2. Attach that zip (`logs\run-*-fahrenheit-logs-*.zip`), the newest `logs\run-*.txt`, the `logs\run-*-gamelogs` folder
   (zipped) and the output of `Check setup.cmd`, and say what you did and what you saw. The FFX VR version is shown at
   the top of the F8 overlay. If the game crashed, Fahrenheit's crash log (above) is what we need most.

**Where the logs are.** Fahrenheit 1.0 keeps one folder per game session under `<game folder>\fahrenheit\logs\`, named
after the date and time the session started (UTC, e.g. `20261220_134501`): Fahrenheit's own logs, one log per module
(ours: `FFXVR.FFXVRModule.log`) and, since 0.2.0, FFX VR's own logs. A bug report is that folder, zipped (`Play.cmd`
does it for you). FFX VR installs no crash handler of its own: Fahrenheit's crash logs are the crash reports.

By default the mod keeps only a small log: `ffxvr_diag.log` in that session folder (startup, versions,
headset and view events, errors; at most 4 MB a session) and `ffxvr_native.log` (a small status snapshot). If we ask for more detail,
turn on the verbose log with the game closed (it only logs more; nothing else changes), play until the
problem shows, and turn it off again afterwards (its log grows up to 64 MB a session):

    powershell -ExecutionPolicy Bypass -File .\tools\set-logging.ps1 -Profile Verbose
    powershell -ExecutionPolicy Bypass -File .\tools\set-logging.ps1 -Profile Release

(The same switch is the **Developer** checkbox at the top right of the F8 overlay. It also shows the developer tools,
and turns on a few automatic captures for the developer; leave it off unless we ask.)

## Standing on

This mod only works because of other people's projects:

- **[Fahrenheit](https://github.com/fahrenheit-crew/fahrenheit)** (fahrenheit-crew) - the mod
  framework the whole thing runs in: it loads the managed module into the game, provides the
  structures for the battle state, party, windows and actors, the call hooks, the file loader
  that serves the texture pack, and the Dear ImGui overlay (through Hexa.NET.ImGui) that our
  settings panel is drawn with.
- **[FFX-60fps](https://github.com/peternguyenst/FFX-60fps)** (peternguyenst) - runs the game at
  a VR-friendly frame rate by interpolating camera and character motion between the game's
  30 Hz logic ticks; its source was also the first map of the exe's camera code.
- **[Farplane](https://github.com/topher-au/Farplane)** (topher-au) - a memory editor whose
  pattern-scanned offsets confirmed ours and led to the game's own battle field roster, which
  the first-person battle view now follows (a reference only; no code taken).
- **[OpenXR](https://www.khronos.org/openxr/)** (Khronos; loader and headers from the official
  NuGet packages) - the headset interface, through Virtual Desktop's VDXR runtime (or SteamVR).
- **[Re-Remastered](https://www.nexusmods.com/finalfantasyxx2hdremaster/mods/244)**
  (HitokageWorshipper) - an optional texture pack, written for ffgriever's External
  File Loader and served here through Fahrenheit's file loader instead.
- The PS2-era modding community's documentation of the game's formats (the VBF archive,
  Phyre assets), and the game's own debug leftovers, read with objdump.

## Building from source

For developers; players need only the release zip. Building needs everything a player needs (see
[Requirements](#requirements): the game, Fahrenheit 1.1.0 (or 1.0.x), the .NET 11 and Visual C++ runtimes, a headset), plus what
`tools\build-mod.ps1` needs:

- **The .NET 11 SDK** (`winget install Microsoft.DotNet.SDK.11`; the usual x64 SDK is fine), with `dotnet` on PATH:
  `build-mod.ps1` stops without an 11.x SDK. It builds the managed half (`ffxvr.dll`).
- **Visual Studio Build Tools 2026** (or Visual Studio) with the **Desktop development with C++** workload: the MSVC
  x86/x64 tools and a Windows SDK, for the native half (`ffxvr_native.dll`, Win32 only). `build-mod.ps1` finds MSBuild
  through `vswhere` (the newest install that has the C++ tools); the project uses that install's default toolset and the
  newest Windows 10/11 SDK installed (`$(DefaultPlatformToolset)`, `WindowsTargetPlatformVersion` 10.0). Tested with Build
  Tools 2026 only.
- **Windows PowerShell 5.1**, which comes with Windows: every command uses `powershell`. PowerShell 7 is not needed.
- **git**, to get the source (the build also writes the commit into the version shown in F8).
- **Network on the first build**: the Fahrenheit SDK (`Fahrenheit.Sdk` and `Fahrenheit` 1.0.0: the mod is built against
  1.0.0 so that it loads into Fahrenheit 1.0.x and 1.1.x alike) is restored from
  nuget.org into `_ext\nuget` (`src/managed/nuget.config`), and the OpenXR loader and headers are downloaded from NuGet
  into `_ext\openxr`. Nothing to install by hand.
- To deploy, the game and Fahrenheit installed: `build-mod.ps1` copies the mod into `<game>\fahrenheit\mods\ffxvr\`
  (`-NoDeploy` builds without them).
- **Python 3** only for the checks (`python3 tests/pins.py`; `bash tests/odsword/run.sh` also needs g++) and for the hand
  and 3D movie tools above.
- For packaging a release (`tools\package-release.ps1`): a free drive letter from J: to W:. The native half is built
  through a temporary `subst` drive, so that `ffxvr_native.pdb` names no folder of your PC; without one the build still
  works, but packaging refuses the pdb ([docs/release.md](docs/release.md), "No personal paths").
- Building Fahrenheit itself from source is optional, and needs more (the vcpkg component and the .NET desktop build
  tools): [INSTALL-ALPHA.md](INSTALL-ALPHA.md), step 4.

Step by step: [INSTALL-ALPHA.md](INSTALL-ALPHA.md); the versions on the developer's PC: [docs/setup.md](docs/setup.md),
"Required".

The source layout, the design documents and the list of every place FFX VR patches the game directly (for other mod
authors): [docs/developers.md](docs/developers.md).

## Licence

MIT - see [LICENSE](LICENSE). Third-party software redistributed with release builds (the
Khronos OpenXR loader, Apache-2.0) and the projects this mod depends on are listed in
[THIRD-PARTY-NOTICES](THIRD-PARTY-NOTICES). Fahrenheit (LGPL-3.0-or-later) is used as a
library and is not part of this repository.

## Disclaimer

An unofficial fan mod. Not affiliated with or endorsed by Square Enix, Meta, Virtual Desktop, or the
Fahrenheit and FFX-60fps projects. Requires a legitimate copy of FINAL FANTASY X/X-2 HD Remaster; no
game files or assets are included. FINAL FANTASY is a registered trademark of Square Enix Holdings
Co., Ltd.
