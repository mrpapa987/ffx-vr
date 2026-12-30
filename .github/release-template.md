<!-- GitHub release notes for vX.Y.Z (tools\publish-release.ps1 fills this in: the brackets, X.Y.Z, the CHANGELOG entry without
     its **Requires** paragraph, which this page has; [art packs] from the art zip's contents). Tick "Set as a pre-release" for
     an -alpha / -beta version. Attach: ffx-vr-X.Y.Z.zip, ffx-vr-X.Y.Z.zip.sha256, ffxvr.zip, ffxvr.zip.sha256, and, when
     made, ffxvr-target-art-X.Y.Z.zip and its .sha256 (docs/release.md section 7). -->
**FFX VR X.Y.Z** - VR for FINAL FANTASY X HD Remaster (Steam, PC), alpha.

Download `ffx-vr-X.Y.Z.zip` below, extract it outside the game folder and follow the `README.md` inside: in short,
double-click `Install.cmd`, read what it says, then double-click `Play.cmd`. Something's wrong? Double-click
`Check setup.cmd` and send its output.
SHA-256: `[paste from ffx-vr-X.Y.Z.zip.sha256]`

**Coming from FFX VR 0.2.0-alpha.2 or 0.2.0-alpha.1?** Close the game, extract `ffx-vr-X.Y.Z.zip` and double-click its
`Install.cmd`; your Fahrenheit 1.0.0 keeps working. **Fahrenheit 1.1.0 is recommended (optional):** close the game;
delete the folder `<game folder>\fahrenheit\bin` (only `bin`); extract `fahrenheit_release_windows_v1.1.0.zip` into
`<game folder>\fahrenheit\`; then `Install.cmd` again, `Check setup.cmd` and `Play.cmd`. Your saves, settings and mods
are kept. (From 0.2.0-alpha.1: at the first start your own hand packs and 3D movie data move into
`<game folder>\fahrenheit\state\global\ffxvr\` by themselves; copy that folder to keep your settings, hands and 3D
movie data.)

**Coming from FFX VR 0.1.0-alpha.2 or older?** Update Fahrenheit too, both together (FFX VR 0.1 does not work on
Fahrenheit 1.x, nor 0.2 and later on the old Fahrenheit): close the game; delete the folder `<game folder>\fahrenheit\bin` (only
`bin`); extract `fahrenheit_release_windows_v1.1.0.zip` into `<game folder>\fahrenheit\`; extract `ffx-vr-X.Y.Z.zip`
and double-click its `Install.cmd` (it offers the .NET 11 runtime and the Visual C++ Redistributable, asking first);
then `Check setup.cmd` and `Play.cmd`. Your saves, settings and other mods are kept; the settings move by themselves at
the first start.

**Using Fahrenheit's mod manager instead? `ffxvr.zip`** is the mod folder alone, in the layout the manager installs
(*Mods > Install Mod*, pick the zip). It skips `Install.cmd`'s checks and offers (.NET 11 and Visual C++, the Fahrenheit
version, the OpenXR runtime) and has none of the tools: download `ffx-vr-X.Y.Z.zip` too and double-click its
`Check setup.cmd` (it only reads), and start the game with its `Play.cmd`, which collects the logs for a bug report.
SHA-256: `[paste from ffxvr.zip.sha256]`

**Requires:** FINAL FANTASY X/X-2 HD Remaster (Steam, current patch) · Fahrenheit
[1.1.0](https://github.com/fahrenheit-crew/fahrenheit/releases/tag/v1.1.0) (the official release zip for Windows,
`fahrenheit_release_windows_v1.1.0.zip`; 1.0.x also works) ·
.NET 11 runtime and Visual C++ Redistributable 14.52.37029 or later (x86 required, x64 recommended; `Install.cmd`
offers to install what is missing) · Quest 3 + Virtual Desktop (VDXR), 90 Hz, SSW Disabled · game V-Sync off (on an
RTX 3080 Ti class GPU: the game at 2560x1440) ·
optional, recommended: [FFX-60fps](https://github.com/peternguyenst/FFX-60fps), its latest release, at `fps=90` and
with **`CFG-MENU=0` in the `[rows]` section of `fps60.ini`** in the game folder (`Install.cmd` offers to set it): with
CFG-MENU on (its default), its rows in the game's Config page start too early under Fahrenheit and the game closes at
startup; with it off, those rows are gone and its settings stay in `fps60.ini`. Also **`PERF-002=0`** there (the same
offer): with it on, FFX-60fps takes the headset's frame pacing for a slow PC and steps the frame rate down (90 to 60).
Tested with FFX-60fps 0.13 on the developer's setup. SteamVR: experimental (the Steam Frame confirmed by a tester; the Valve Index controllers untested).

**Tested on one setup only:** Quest 3, Virtual Desktop (VDXR), RTX 3080 Ti.

**F7 / F8:** F7 opens Fahrenheit's own settings (FFX-60fps uses F7 too; on Fahrenheit 1.1.0 the game pauses while it
is open); F8 is FFX VR's menu and the one place for its
settings (kept in Fahrenheit's state folder since 0.2.0-alpha.1: the first start moves an old `ffxvr.ini` there).

**HD texture pack caution:** the Re-Remastered pack is optional and caused performance problems on the developer's
RTX 3080 Ti: not recommended without stronger hardware. It also needs a lot of disk space (the Medium pack is about
18 GB of loose files once installed).

**Optional download: `ffxvr-target-art-X.Y.Z.zip`** - [art packs]. **AI-generated art**
(generated with Google Gemini and upscaled with Upscayl by the project owner; no rights claimed, free to use). Extract
it into the folder that contains `ffx-vr-X.Y.Z` (so the two merge; not into a folder of its own), then run
`tools\install-mod.ps1`, which says whether it found the art. Without it the mod draws plain targets.
SHA-256: `[paste from ffxvr-target-art-X.Y.Z.zip.sha256]`

**Controls:** `docs\img\controls.png` and `docs\img\controls-chords.png` in the zip show every button and chord.

**Testers:** `TESTING.md` in the zip says what to try in about an hour and what to send back.

### Changes
[the CHANGELOG entry]

### Known issues
[from the CHANGELOG / README]

**Bugs:** please report them in this repository's Issues with the output of `Check setup.cmd` and the logs from
`Play.cmd` (`tools\run-ffx.ps1`; above all the zip of Fahrenheit's logs folder of that session, which it makes), never to
the Fahrenheit or FFX-60fps projects. Fahrenheit's crash logs (`fahrenheit\crash\*.log`) contain your Windows user
name: look before you post one, and send a `.dmp` only privately. Unofficial fan mod; not affiliated with Square Enix. No game files included.
