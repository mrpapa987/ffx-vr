# FFX VR: tester checklist

Thank you for testing. FFX VR has been developed and tested on **one setup only** (Quest 3, Virtual Desktop with VDXR,
an RTX 3080 Ti), so what happens on yours is exactly what we need to know. This list is ordered most important first
and takes about an hour; if you only have 15 minutes, do the first section. You do not have to finish it: a report on
the part you did is worth more than no report.

Quoted names such as "Steady view during scripted moves" are the exact labels in the F8 menu. The three `.cmd` files in
the extracted `ffx-vr-<version>` folder (`Install.cmd`, `Play.cmd`, `Check setup.cmd`) are double-clicked; don't
double-click the `.ps1` files (they open in Notepad). Every other command is run from that folder (the one with
`README.md` and `tools\` in it), in PowerShell, not as administrator.

**Please test without the Re-Remastered HD texture pack first.** It caused performance problems on the developer's
RTX 3080 Ti and needs a lot of disk space (about 18 GB for the Medium pack); with it installed we cannot tell its cost
from the mod's.

## New in 0.3.0 (read this if you tested an older build)

What to try first; each item is in its section below, and the CHANGELOG has the details:

- **The first battle** of a session starts without the short pause it used to have.
- **The 3D cinema screen on demand** (right grip + left stick click, or Delete), its grab (a grip and its stick: nearer /
  farther; both grips: bigger / smaller), your hands in front of it, and the game's text just in front of its picture
  (section 3).
- **F8 > View > First person**: with "follow the head", "Eye offset from the head" (lower it if you feel too tall) and
  "Head smoothing". **F8 > View > Panels**: "Panel height (m)" and "tilt (deg)" for the floating panel (section 3).
- **FFX-60fps's PERF-002**: `Install.cmd` now also offers `PERF-002=0` in `fps60.ini` (section 1).
- **Fahrenheit 1.1.0** is recommended (below).

## Fahrenheit: 1.1.0 recommended, 1.0.x still works (read this if you tested an older build)

FFX VR 0.3.0 runs on **Fahrenheit 1.1.0** (recommended) and on 1.0.x. On a 1.0.x, `Install.cmd` and `Check setup.cmd`
say that 1.1.0 is recommended: updating is optional.
The Fahrenheit that FFX VR 0.1.0-alpha.2 and older ran on (1.0.0-alpha12) does not work with it, and FFX VR 0.1 does
not work on Fahrenheit 1.x: then update both together. The steps are the same (your saves, settings and other mods are
kept; from 0.1, your settings move by themselves at the first start):

1. Close the game. Delete the folder `<game folder>\fahrenheit\bin`. Only `bin`.
2. Download `fahrenheit_release_windows_v1.1.0.zip` (the Windows one) from Fahrenheit's releases page and extract it
   into `<game folder>\fahrenheit\` (README section 2).
3. Double-click the new `Install.cmd`. It offers to install what Fahrenheit needs: the .NET 11 runtime and the
   Visual C++ Redistributable (x86 required, x64 recommended).
4. Double-click `Check setup.cmd` (no FAIL lines), then `Play.cmd`.

Three things are different with Fahrenheit 1.x (compared with the alphas):

- **F7** opens Fahrenheit's own settings screen; with 1.1.0 the game pauses while it is open. **F8** is still FFX VR's
  menu. (FFX-60fps uses F7 too.)
- **Fahrenheit has a mod manager now.** You do not need it. If you use it, close it before you run `Install.cmd`, and
  start VR with `Play.cmd` (it collects the logs).
- **Crash logs.** Fahrenheit writes `<game folder>\fahrenheit\crash\*.log` and `*.dmp`. See "If the game crashes or
  freezes" at the end.

## Write these down first (2 minutes)

- PC: GPU, CPU, Windows version.
- Headset, Virtual Desktop version, and its settings: **refresh rate** (90 Hz with FFX-60fps at `fps=90` recommended;
  120 Hz with `fps=60` works),
  **SSW** (should be Disabled), quality preset, codec and bitrate if you changed them.
- OpenXR runtime (VDXR is the tested one; SteamVR is experimental, the Steam Frame confirmed working by a tester;
  `Check setup.cmd` prints what it finds).
- The game's resolution and V-Sync (should be off), whether FFX-60fps is installed, which version, at what `fps=` and
  with `CFG-MENU=0` and `PERF-002=0`, and whether a texture pack is installed.

## If you only have 15 minutes

1. **Install** on a game folder that has never had FFX VR (README sections 1 to 5). Unblock the zip before extracting it
   (right-click > Properties > Unblock); if Windows still says "Windows protected your PC", that is expected (the files
   are not code-signed): More info > Run anyway. Then double-click **`Install.cmd`**
   (or `powershell -ExecutionPolicy Bypass -File .\tools\install-mod.ps1`).
   Copy everything it prints into your report. Right looks like: every `[checks]` line found (Fahrenheit
   `1.1.0 (c649d29, official release)`, or a 1.0.x with a note that 1.1.0 is recommended; a version after `.NET 11 x86`, `.NET 11 x64`, `Visual C++ x86` and
   `Visual C++ x64`, `OpenXR (32-bit)    : VDXR`), six files listed
   under `[install]` plus `hands\generic-glove\` and `hands\generic\`, `added 'ffxvr' to mods\loadorder`,
   `no settings yet` (under `[settings and logging]`), then the `[setup check]` list with no `FAIL` line, then `Installed. Start the game: ...`. A line
   saying the optional target art was not found is fine: it is a separate download. If it says "Not installed", do
   what it says and double-click `Install.cmd` again.
2. **Copy your saves in** (game closed). Fahrenheit keeps its own save set, so without this the load screen is empty:
   `powershell -ExecutionPolicy Bypass -File .\tools\import-steam-saves.ps1`
3. **Start** with Virtual Desktop connected first: double-click **`Play.cmd`**
   (or `powershell -ExecutionPolicy Bypass -File .\tools\run-ffx.ps1`). If the game closes at a white window right
   after starting, double-click `Check setup.cmd`: it says when the crash was in FFX-60fps, and whether `CFG-MENU=0` is
   set under `[rows]` in `fps60.ini` (the fix: README section 3; `Install.cmd` offers to set it). If it still closes,
   try without FFX-60fps (README section 3).
4. Load a save in the field. The FFX VR window is already open (**F8** hides and shows it): tick **Headset** (top
   left). The picture should appear in the headset, in 3D, and follow your head.
5. Press **right grip + right stick click** until you are in first person (the first view after ticking Headset is the
   seat view, the game's own camera position). Walk, turn with the right stick, look at your hands.
6. Get into one battle, win it, then quit **through the game's menu**.
7. Send the logs and your notes (the last section).

The five questions that matter most: Did it install without an error? Did the headset show the game in 3D? Was it
comfortable (smooth when you turn your head, smooth when you turn with the stick)? Did anything look wrong (say where)?
What does the frame / GPU line at the top of F8 say (see "Performance")?

## The full pass (about an hour)

### 1. Install (10 minutes)

As above. Also worth noting:

- Anything Windows asked on the way (SmartScreen, antivirus: the DLLs are not code-signed).
- Whether `install-mod.ps1` found the game by itself.
- If a .NET 11 runtime or a Visual C++ Redistributable was missing or too old: did `Install.cmd` list clearly what
  it would install and from where, and ask first, in one question? Did `y` install them (and did Windows show a UAC
  prompt), and did the install then go on? (Enter must install nothing.) Did you see winget's own messages while it
  ran, and its exit code after each?
- **If something was still missing after winget**, please send the whole output: winget may take the other
  architecture's package for the one asked for and install nothing ("no applicable upgrade"). Install.cmd should then
  say which part is still missing and give the download page.
- Was only an **x64** part missing? Then Install.cmd should warn and install the mod all the same (only Fahrenheit's
  own launcher and mod manager need the x64 parts).
- Updating from an older build: did Install.cmd stop at the old Fahrenheit and print the update steps? After the
  update, are your saves and settings still there?
- **Your settings moved (updating from 0.1.0-alpha.2 or older).** Before the first start, `Check setup.cmd`'s `Settings`
  line should say they are still in the old `ffxvr.ini`. Start the game once and close it: F8 should show your own
  values (your view, scale, hands), `<game folder>\fahrenheit\mods\ffxvr\` should now have `ffxvr.ini.migrated` instead
  of `ffxvr.ini`, and `Check setup.cmd` should say they are in Fahrenheit's global state
  (`state\global\ffxvr\FFXVR.FFXVRModule`), moved from `ffxvr.ini`. Change a setting in F8, restart: is it kept?
- **With FFX-60fps installed:** did `Install.cmd` explain CFG-MENU and PERF-002 (only the ones still on) and ask one
  question for both? After `y`: `fps60.ini.ffxvr-bak` next to `fps60.ini`, and `Check setup.cmd` shows PASS for both.
- **On Fahrenheit 1.0.x:** `Install.cmd` and `Check setup.cmd` should say that it works and that 1.1.0 is recommended,
  with the update steps; on 1.1.0, the Version line is a PASS with no such note.
- Run `Install.cmd` a second time: it should say `'ffxvr' already in mods\loadorder` and change nothing else.
- Double-click `Check setup.cmd`: copy its output (also in `logs\setup-check-*.txt`) into your report, and say whether
  any line looks wrong for your PC.

### 2. First run: what you should see (5 minutes)

- Without the headset ticked, the game plays on the monitor as usual.
- The FFX VR window is open when the game starts for the first time; **F8** hides it and shows it again. It has a header with **Headset**, **Recentre**, a status line, a frame / GPU / VRAM line
  and the version (`FFX VR 0.3.0-alpha.1+<commit>`), then the tabs **View, Controls, Battle, Overdrives, Movies,
  Hands**. There should be **no** amber "log: N on" in the header and **no** Developer tab.
- Tick **Headset**: the 3D picture appears in the headset at the next 3D scene. It starts in the **seat** view.
- In the headset the F8 menu is a panel in the room, about 1 m ahead. Hold the **left grip**, then press the **left
  menu button**: it closes; the same again opens it. Point at it with a controller: a beam and a dot; the **trigger**
  clicks, the **stick** scrolls. Squeeze a grip on it to move it; **Bring here** puts it back in front of you.
- Open each tab on the panel (View, Controls, Battle, Overdrives, Movies, Hands). Nothing should be cut off at the
  panel's right edge: a row too wide for it continues on the next line. If something still is, tell us which tab and
  which setting.
- View > Starting > "Start in the headset" makes the next launch go straight into the headset, in first person.
- Quit through the game's menu. When the game closes, `run-ffx.ps1` prints where it collected the logs.

### 3. Views and controls (10 minutes)

The two pictures show every button and chord (the files are in `docs\img\` if your viewer shows no pictures here):

![The controllers: what every button does](img/controls.png)

![The chords and gestures the mod adds](img/controls-chords.png)

Try each, and note any that does nothing or does the wrong thing:

- **Right grip + right stick click**: first person, third person, diorama, in turn (keyboard: End).
- **Right grip + left stick click** (keyboard: Delete): the 3D cinema screen (the game's camera on the big screen, in
  3D); again: back to the view you were in. Try it in a cutscene and in a battle.
- On the 3D cinema screen: your hands show in front of it (not in battle); hold a grip and push that hand's stick up /
  down: the screen moves farther / nearer (a short buzz as you grab); hold both grips and move your hands apart /
  together: it grows / shrinks; let go and leave the screen and come back: it kept its size and distance. A quick squeeze
  is still LB / RB; the character never walks and the view never turns while you hold the screen.
- On the 3D cinema screen, in a cutscene with subtitles and in a battle: the text lines up with the picture and sits a
  little in front of it, easy to read, with nothing of the scene in front of it; your hands are in front of the text.
  F8 > View > "Cinema text": "on the floating panel" moves it to the panel, "in the picture" puts it back on the screen.
- **Right stick**: smooth turning. Is it as smooth as turning your head? (F8 > Controls > Turning > "Extra-smooth stick
  turning (headset rate)" is on by default.)
- Hold the **Meta** button (or press Home): the view recentres.
- **Diorama**: hold one grip and move your hand (the world moves); both grips: turn, tilt and scale it.
  **Left grip + left stick click** resets the view.
- **First person**: your own body is hidden, your shadow stays. Walking goes where you look.
- A menu (the game's main menu, a shop, dialogue): on a panel in front of you, readable.
- A save sphere: Fahrenheit's save / load screen works with the left stick, A / B, and the grips page the list.
- **Keyboard and controllers with the menu open (GitHub #4)**: with the F8 panel open in the headset, click something
  on it with the laser, point away from it and walk with the left stick, then press the arrow keys and Enter on the
  keyboard: both should move the game, and no setting in F8 should change (its highlight stays put). Close
  F8, untick **Headset** in it, tick it again: the keyboard and the controllers should still work at once. If either
  does nothing, F8 > Developer > Logging & status > Headset and controllers shows "game pad slot 0" (the device the game
  reads) and "ImGui capture": copy both lines into your report, and say what `Check setup.cmd` lists under
  `[Game controllers]`.
- **SteamVR (experimental: the Steam Frame confirmed working by a tester; the Valve Index untested, testers welcome)**: with a Steam Frame or Valve Index
  controllers, check that both sticks, both triggers and grips, and the face buttons work. The Quest layout carries
  over: on the Steam Frame the left d-pad's down is X and its up, left and right are Y, the right A is A and the right
  B, X and Y are B, and the View button is the left menu button; on the Index the A / B buttons of each hand are A / B
  (right) and X / Y (left), and a firm press of the left trackpad is the left menu button. Check that the left menu
  button opens the game's main menu (Start), and with the left grip held the F8 menu. Send the
  `xr: bindings for ...` and `xr: interaction profile now: ...` lines from `ffxvr_diag.log` (they say which binding
  SteamVR chose).

### 4. Your hands (5 minutes)

In first person in the field (F8 > Hands > "VR hands: your own hands at the controllers" is on for a fresh install):

- A pair of dark gloved hands at your controllers. The fingers follow the trigger, the grip, and your thumb resting
  on the buttons or the stick. Are they where your real hands are?
- **Tap to press**: face a person or a chest, squeeze a grip and push that hand forward about 10 cm. It should press
  confirm (talk, open) with a short tick on that controller, and not while a text box is up.
- The hands are not drawn in battle, in menus or in movies: that is intended.

### 5. A battle (10 minutes)

- **First person**: you look through the eyes of a party member on the field; only your own character is hidden (F8 >
  View > First person > "Your body in battle" is "hide by model (only your own character)"). The other two party
  members and the enemies should all be visible for the whole battle, also while someone attacks.
- The battle command window is on the panel; the target cursor (a hand) is in 3D over its target.
- A **quick squeeze** of the left grip opens the switch list (the next squeeze: the next character); of the right
  grip: one row back in the turn order. **Y** defends. **Left grip + right stick click**: the next party member's eyes.
- **Diorama** (right grip + right stick click until you see the table): the table is centred on the fight (F8 >
  Battle > "Battle diorama: centre on the fight"), starts each battle at the default view looking from the party
  toward the enemies ("Battle diorama: start each battle from the default view"), and stays still while characters run
  in to attack. Move it with the grips: it should stay as you put it for that battle, and after the battle the field's
  diorama view should be as you left it before.
- **Third person** (right grip + right stick click until you are behind your character): everyone should stay
  visible here too. Use **Pray** with Yuna, and watch an enemy cast a spell at you (an Aerouge's Thundara, for one):
  nobody else should vanish while it plays. Try the same in first person and in the diorama.
- If you have **Holy** (or any big spell, overdrive or aeon attack): cast it once in first person and once in the
  diorama. With F8 > Battle > "Characters a spell draws by itself" on "in 3D", the target and the effects should be in
  the 3D view and the battle menus should stay on their panel. Tell us which spell and what you saw.
- When the battle starts and ends: is the transition comfortable? The first battle of a session should start without a
  short pause. With FFX-60fps at `fps=90` and `PERF-002=0`, the battle should stay at 90 (F8's frame line; `fps60.log`
  has no "PERF-002: ... not held" lines).

### 6. A Cloister of Trials: Djose (10 minutes, if you have a save there)

In first person, with VR hands on (F8 > Hands > "Grab spheres with your hands (Cloisters of Trials)"):

- Reach toward a sphere or an empty recess: a label appears near your hand ("Take ...", "Insert ...", "Empty recess",
  "Hands full"). "Step closer" means walk nearer first.
- With the label showing, squeeze that hand's grip: the sphere is taken or placed, and no prompt is left for you to
  answer. The carried sphere sits in your palm ("Carried sphere in your hand").
- "Fast sphere grab" (with its "speed" slider) makes the game's own animation pass quickly. Was it comfortable?
- The Destruction Sphere, and the other cloisters, still need the A button: that is known.
- If the game is not in English, the grip presses A once and the game's prompt shows as usual: that is known too.

### 7. Overdrives (5 minutes, optional)

- F8 > Overdrives > Bushido targets > **Practice targets** (headset on; no battle needed): targets appear in front of
  you, one at a time; cut each along its arrow with either hand. Are they at a comfortable place and height?
- For the real thing, "Auron's Bushido:" is on "strike the targets" for a fresh install; "Overdrives always ready"
  lets you use an overdrive in any battle (while it is ticked the gauge is not spent, so a save made then keeps a full gauge).
- Lulu's Fury: draw circles with a controller ("Lulu: circles for Fury"). A countdown bar sits in front of you (above the
  ring with "above your hand (as before)"; the ornate one with the optional art zip, a plain one without): does it run down
  with the game's timer, and can you read it?
  - At its right end, Fury's hit count ("x5"): does it go up as the game counts your circles?
  - The game's own Fury window (its count, gauge and caption) is hidden while ours shows ("Hide the game's Fury window", on
    by default); after the intro its plates and frame scene go too. Send the log's `odf:` lines (one per Fury) and the
    launch lines starting `odf:`.
  - (The culling fix) The plain countdown, its dark plate and the count are solid, not see-through, and Lulu's ring shows
    whichever way you circle.
- Tidus's Swordplay: tick "Tidus: swing for Swordplay" first (it is off by default, and our bar exists only with it).
  - The bar is straight out in front of you, at eye level, and follows your head slowly. Nothing of the game's UI should draw
    over it, and it should look nearer than the UI. It also stays in view when you look down at your hands. F8 > Overdrives,
    "Swordplay / Fury bar:", has "in front of you" and "above your hand (as before)", with the distance and the height.
  - With the art zip, it is the ornate bar (golden zone, two pointers pinching the cursor). It should look solid: nothing
    shows through it.
  - (The culling fix) Without the art zip, the plain bar is there at all now (a dark bar, the green zone, the white cursor,
    green or red marks where your swings landed), and so is the light blade from the right controller (when the real sword is
    not in your hand). Neither was drawn in the headset before this build.
  - The game's own Swordplay bar is hidden from the intro to the result ("Hide the game's Swordplay bar", on by default).
    Once the intro has played, its background plates and frame scene go too ("and the window's frame scene").
    Only the game's timer and the intro and result animations stay.
  - With "Weapon in your hand" on (first person): in Swordplay and in Bushido's strike the targets the sword stays in your
    right hand exactly as in the rest of the battle (its angle must not change when the bar or the targets appear), and it
    is that sword, along its blade, that swings and cuts.
  - Auron's Bushido with "strike the targets": the game's Bushido row and, after the intro, its frame scene are hidden
    ("Hide the game's Bushido row").
  - Can you time a swing by it? Untick the swing: the game's own bar must be back.
  - F8 > Overdrives shows, under "Overdrive bar art (local pack)", whether the art loaded and the last window's verdict.
    Send the log's `odb:` lines (one per Swordplay) and `odt:` lines (one per Bushido), with the launch lines
    starting `odb:` and `odt:`.

### Optional: the extras (only if you want to; each is independent)

- **3D movies** (an NVIDIA GPU with 8 GB or more; about 40 minutes, once): double-click `Make 3D movies.cmd`. Does its
  first screen say clearly what it needs? Without Python or ffmpeg, does it say which `winget install` line to run?
  Choose **P** first: two movies and check videos in `<game folder>\fahrenheit\state\global\ffxvr\fmvdepth\preview\`
  (private: do not send them).
  Then run it again with **Y**. In game, tick F8 > Movies > "Movies in 3D" and watch the opening movie: depth, comfort,
  any flicker? Send how long it took (the converter's own log is `fmvdepth\convert.log`: send its last lines, not the
  depth) and your GPU.
- **Your own hands** (a character model `.obj` you own, Python 3 with numpy): drag the `.obj` onto `Make my hands.cmd`,
  give a name, then F8 > Hands > hand model > rescan and pick it. Do both hands look right, fingers included? Do not
  send the pack or the model (they are private): describe it, or send a screenshot of the hands only.
  The pack goes into `<game folder>\fahrenheit\state\global\ffxvr\hands\<name>\`.
- `Check setup.cmd` should list both under "FFX VR" as INFO lines ("Own hands", "3D movies") and say where they are
  ("Your data": Fahrenheit's state folder). **Had hands or 3D movies from 0.2.0-alpha.1?** Copy
  `<game folder>\fahrenheit\state\global\ffxvr\` and `<game folder>\fahrenheit\mods\ffxvr\hands\` and `...\mods\ffxvr\fmvdepth\`
  somewhere safe first. After the first start of this version they should be in the state folder (the module log says
  "data: moved your own data ..."), and still work in game.

### 8. Without the headset, and uninstalling (5 minutes)

- Start the game with Virtual Desktop **not** connected: it should play on the monitor, with the FFX VR window there
  as before (F8 hides and shows it).
- `powershell -ExecutionPolicy Bypass -File .\tools\install-mod.ps1 -Uninstall` removes the mod and lists what it left
  (old logs and captures) and where your settings, own hands and 3D movie data are kept; add `-Purge` to delete the mod
  folder's files too (your settings, own hands and 3D movie data stay in `<game folder>\fahrenheit\state\global\ffxvr\`, the
  output says where). Does the game then start without FFX VR?

## Performance: what to record

At the top of the F8 overlay is one line like `frame 16.7 ms, GPU 9.8 of ~13.5 ms knee, vram 3400 / 11300 MB` (those
numbers are only an example). Hover it for the full text. Please record that line, and from the full text `extra
frames N/s`, `dropped (slots repeated) N/s` and `fresh frames late N%`, in three places:

1. standing in a town or village,
2. in a battle,
3. the heaviest place you found (say where).

With each: the view you were in, and the headset refresh rate. If the header shows an amber "Over the knee" warning,
or the picture is blurry and the header says "Game renders at ..., below the headset's per-eye ...", note that too.
If it struggles, try `powershell -ExecutionPolicy Bypass -File .\tools\game-settings.ps1 -Profile vr` with the game
and its launcher closed (2560x1440 instead of 4K; `-Profile flat` puts your own settings back) and record the same three
lines again. The desktop can stay at 4K: a 2560x1440 game on a 4K desktop used to crash at the title when the monitor
does not list 2560x1440 (the game's own Esc menu), and this build patches that at launch (res-fix). Say whether it
starts, and send the log's `res:` and `resolution:` lines. If it still crashes at the title, add 2560x1440 as a custom
resolution in NVIDIA Control Panel (Display > Change resolution > Customize) and try again; with it, `-Desktop 2560x1440`
on that command and `.\tools\run-ffx.ps1 -Desktop 2560x1440` switch the desktop for the run and back (say whether it did,
and whether anything on your other displays moved). `.\tools\desktop-res.ps1` alone lists the sizes your display offers. Recommended with it: Virtual
Desktop at 90 Hz and `-Fps 90` (FFX-60fps at 90), V-Sync off, the mod's anti-aliasing 4x.

## What to send back, and how

1. **The logs.** Start the game with `Play.cmd` (`tools\run-ffx.ps1`) every time. When the game closes it copies that run's logs
   into the `logs\` folder next to `tools\`: `logs\run-<date>-<time>.txt` (the console),
   `logs\run-<date>-<time>-fahrenheit-logs-<session>.zip` (**Fahrenheit's logs folder of that session, zipped**: what
   Fahrenheit asks for with a bug report; it holds Fahrenheit's logs, the FFX VR module log and the mod's own
   `ffxvr_diag.log` and `ffxvr_native.log`) and `logs\run-<date>-<time>-gamelogs\` (the same logs loose, `fps60.log`,
   that run's crash logs, and a copy of your settings, `fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule`). Zip the
   whole `logs\` folder.
2. **If you did not use `run-ffx.ps1`**: the settings file `<game folder>\fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule`
   as well (it holds the mod's settings only; before your first start of 0.2.0, `ffxvr.ini` in
   `<game folder>\fahrenheit\mods\ffxvr\`).
3. **What `install-mod.ps1` printed, and the output of `Check setup.cmd`** (`logs\setup-check-*.txt`, in the zipped
   `logs\` folder), and your notes from "Write these down first" and "Performance".
4. **What went wrong, one item each**: where in the game, which view, what you did, what you saw, what you expected. A
   screenshot or a short clip from Virtual Desktop helps a lot for anything visual.

Send it as an issue at <https://github.com/mrpapa987/ffx-vr/issues>, with the zip attached: New issue > "Bug report",
one issue per problem. For your general notes use the same form and title it "Tester report". Never report FFX VR problems to the
Fahrenheit or FFX-60fps projects.

The logs name your game folder's path and describe your PC (GPU, Windows version, headset runtime); look through them
first if that matters to you. A `logs\run-*-gamelogs\fahrenheit\crash\` folder holds Fahrenheit's crash logs of that
run: they also name your Windows user folder. Look at them, or leave that folder out of the zip.

**If we ask for a more detailed log**, with the game closed:

```
powershell -ExecutionPolicy Bypass -File .\tools\set-logging.ps1 -Profile Verbose
```

Play until the problem shows, quit through the game's menu, send the new `logs\run-*` files, then switch back (the
verbose log grows up to 64 MB a session):

```
powershell -ExecutionPolicy Bypass -File .\tools\set-logging.ps1 -Profile Release
```

The verbose log only writes more to `ffxvr_diag.log` (in the session's folder under `<game folder>\fahrenheit\logs\`);
it changes nothing else about how the game runs.

**If the game crashes or freezes**: note what you were doing, and send the logs of that run all the same (`run-ffx.ps1`
still collects them once the game's window is gone). If it did not: zip that session's folder under
`<game folder>\fahrenheit\logs\` yourself (one folder per game session, named after the date and time it started, in
UTC: the newest one is the last session) and send that zip, with Fahrenheit's crash log (below). FFX VR installs no
crash handler of its own: Fahrenheit's crash logs and the session folder are what we need. (F8 > Developer has a "crash
last words" option for the developer: leave it off.)

**Fahrenheit's crash logs.** Fahrenheit 1.0 writes a crash log and a dump into `<game folder>\fahrenheit\crash\` (a
`.log` and a `.dmp`, named after the time).

- **A freeze of up to a minute** is Fahrenheit writing them. Wait for it before you close anything.
- **One can appear without a crash.** Fahrenheit also writes them for an error that the game or a driver went on to
  handle. If the game went on, say so in your report.
- `Play.cmd` copies that run's `.log` files into the `logs\run-*-gamelogs` folder and tells you. It never copies a
  `.dmp`.
- **They contain your Windows user name** (in folder paths). Look at a `.log` before you attach it to a public issue.
  **Do not attach a `.dmp` to a public issue**: if we need one, we will ask, and you send it privately.
