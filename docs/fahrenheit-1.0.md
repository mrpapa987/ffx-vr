# Moving to Fahrenheit 1.0 (and .NET 11): checklist

Written 13 Dec 2026, against Fahrenheit 1.0.0-alpha12 (the release FFX VR 0.1.0-alpha.2 is tested with). Tick these off
when Fahrenheit's next release comes out. Upstream docs (paths in
[fahrenheit-crew/fahrenheit](https://github.com/fahrenheit-crew/fahrenheit)): `docs/guides/guide-install.md`,
`docs/guides/guide-compat.md`, `docs/guides/guide-error-reporting.md`, `docs/design/settings.md`, `docs/design/install-structure.md`.
Re-read them at the release: what is below is what they said on 12 Dec 2026.

## The build

- [ ] `src/managed/ffxvr.csproj`: `Sdk="Fahrenheit.Sdk/<new version>"`.
- [ ] `tools/paths.ps1`: `$FfxvrFhVersion` and `$FfxvrFhCommit` (the tag's commit); `tools/build-mod.ps1` checks the csproj
      against `$FfxvrFhVersion`, and `package-release.ps1` too.
- [ ] The .NET 11 SDK on the build PC (`docs/setup.md`'s toolchain table: today .NET SDK 10.0.201).
- [ ] The zip README's `{FAHRENHEIT_RELEASE}` / `{FAHRENHEIT_COMMIT}` come from `paths.ps1`: check the download file name in
      section 2 (`fahrenheit_release_<release>.zip`) still matches upstream's asset name.

## The runtime requirements (guide-install)

Upstream: **.NET 11 in both x86 and x64**, and the **Visual C++ Redistributable in both x86 and x64**.

- [ ] `packaging/install-mod.ps1`: the detection (`Get-FfxvrDotnet86` in `paths.ps1` looks for a 32-bit `10.*` runtime; add
      11 x86 and x64, and the VC++ x86 and x64 redistributables) and the Install.cmd offer (the callout and the "Install it
      now? [y/N]" prompt, `-InstallDotNet`): one winget line each, checked against winget at the time, likely
      `Microsoft.DotNet.Runtime.11` with `--architecture x86` and `--architecture x64`, and
      `Microsoft.VCRedist.2015+.x86` / `Microsoft.VCRedist.2015+.x64`.
- [ ] `tools/check-setup.ps1`: the same checks (read-only), each FAIL with its fix ("Install.cmd can install it for you").
- [ ] Docs: README-zip sections 1 and 2 and the quick start, `docs/setup.md`, TESTING.md (`docs/tester-checklist.md`),
      README.md, the CHANGELOG.
- [ ] Replace every ".NET 10" mention. As of this writing: `CHANGELOG.md` (history: leave the old entries),
      `INSTALL-ALPHA.md`, `README.md`, `docs/design-notes.md` (history), `docs/setup.md`, `docs/tester-checklist.md`,
      `packaging/README-zip.md`, `packaging/install-mod.ps1`, `tools/build-mod.ps1`, `tools/check-setup.ps1`, `tools/paths.ps1`
      (`grep -rn "NET 10\|Runtime\.10\|dotnet/10" --include=*.md --include=*.ps1 .`). The tests that pin them: scratch
      `setup_chk` (case.ps1, e2e.ps1, dotnet.ps1).

## The install location

Upstream now says: extract Fahrenheit **anywhere** and run `fhstage0.exe <path to FFX.exe>`; mods go in Fahrenheit's own
`mods` folder with its `loadorder`.

- [ ] Support both that and today's `<game>\fahrenheit\` in `tools/paths.ps1` (a finder for the Fahrenheit folder, an
      override like `$FfxvrGameOverride`), `packaging/install-mod.ps1` (where `mods\ffxvr\` goes), `tools/check-setup.ps1`
      (its Fahrenheit section and the "wrong place" FAILs), `tools/run-ffx.ps1` and `Play.cmd` (the game's path as an
      argument), and the docs (README-zip section 2, setup.md).
- [ ] The private folders keep their rules wherever the mod folder is: `fmvdepth\`, the player's own `hands\<pack>\`.

## Fahrenheit's new launcher and mod manager

- [ ] `fhmodmgr` and the Start launcher (it warns about a missing .NET). Decide: does `Play.cmd` start the game through
      them, or keep `run-ffx.ps1` (it collects our logs)? Does `install-mod.ps1` still edit `loadorder`, or hand the mod to
      the manager?

## Load order and hooks

- [ ] The runtime now loads after other mods (upstream #414): re-test our hooks (the import hook, the call-site patches,
      xipad's chain, the limiter probe) and the `loadorder` line.

## Changed contracts to re-check

- [ ] Texture loading (#379), if we use it (the HD texture pack goes through Fahrenheit's file serving).
- [ ] The printf hook signatures.
- [ ] FhCall table changes.
- [ ] `FhEncoding.decode` (unchanged as of 12 Dec 2026).
- [ ] The save screen's state is internal to Fahrenheit (`FhSaves.pal_state_screen` in `src/core/save_pal.cs`; it was
      `FhSavePal` before #374): we only read its address (0x8CB994), which is unchanged.
- [ ] The ffx-rust symbol map is unaffected (the same FFX.exe).

## Crash handling and logs

- [ ] Noncontinuable exceptions now stop the game (#388): our guarded reads (`ffxvr_safe_read`, the SEH blocks) must stay
      continuable.
- [ ] **Upstream's rule for modders** (`docs/guides/guide-error-reporting.md`, "For modders"): "**Never** install your own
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
- [ ] Stage 0's error logs and upstream's guide-error-reporting: point TESTING.md and `check-setup.ps1` at them (where they
      are written, what to send).

## Compatibility notes to adopt (guide-compat)

- [ ] Special K needs `--extdbg`; RivaTuner (RTSS) needs Detours hooking; Malwarebytes' AMSI can block the runtime; never
      as administrator (we already say so). Consider `check-setup.ps1` INFO / WARN lines for RTSS and Special K.

## Keys and settings

- [ ] **F7 is Fahrenheit's settings screen**, and FFX-60fps also uses F7: say so in our controls notes (README-zip
      Controls, setup.md; F8 stays ours).
- [ ] Opportunity: Fahrenheit's game-styled settings UI (`FhSettingProvider` with the FFX-styled renderer,
      `docs/design/settings.md`) for the "simple player settings page" backlog item.

## Verify after the move

- [ ] Build (`tools/build-mod.ps1`), package (`tools/package-release.ps1`), install from the zip on a PC with only the new
      requirements, `Check setup.cmd` all PASS.
- [ ] The game starts through `Play.cmd`; the FFX VR window (F8) and Fahrenheit's (F7) both open; the log has no hook
      failures (the launch lines: xipad, res-fix, the row and bar patches).
- [ ] Headset: first person, a battle, a menu panel, an FMV on the screen (and in 3D with depth), blitzball's screen.
- [ ] The VR controllers at startup with no PC controller (xipad), on Quest/VDXR and, if a tester can, the Steam Frame.
- [ ] Overdrives: Lulu's circles, Auron's targets with the sword, Tidus's swing with the sword.
- [ ] Saves: Fahrenheit's save screen, `import-steam-saves.ps1`.
- [ ] A forced crash (developer) reaches upstream's error log and ours.
- [ ] Every scratch suite chain (`resfix_chk/run_all.sh --suites`, `odsword_chk`, `extras_chk`, `setup_chk`, `xipad_chk`,
      `xrbind_chk`), with the pins for ".NET 10" and the Fahrenheit version updated.
