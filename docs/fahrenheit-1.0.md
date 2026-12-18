# Moving to Fahrenheit 1.0 (and .NET 11): checklist

Written 13 Dec 2026, against Fahrenheit 1.0.0-alpha12 (the release FFX VR 0.1.0-alpha.2 is tested with). Tick these off
when Fahrenheit's next release comes out. Upstream docs (paths in
[fahrenheit-crew/fahrenheit](https://github.com/fahrenheit-crew/fahrenheit)): `docs/guides/guide-install.md`,
`docs/guides/guide-compat.md`, `docs/guides/guide-error-reporting.md`, `docs/design/settings.md`, `docs/design/install-structure.md`.
Re-read them at the release: what is below is what they said on 12 Dec 2026.

**18 Dec 2026: Fahrenheit 1.0.0 is out (tag `v1.0.0`, commit 4892fc6). Branch `fh-1.0` does the move in phases. Phase 1
(the build) is ticked below; `python3 tests/pins.py` checks it and lists what Phase 2 (the player's tools and the docs)
still has to change.**

## The build

- [x] `src/managed/ffxvr.csproj`: `Sdk="Fahrenheit.Sdk/1.0.0"`, version 0.2.0-alpha.1 (Phase 1).
- [x] `tools/paths.ps1`: `$FfxvrFhVersion = '1.0.0'` and `$FfxvrFhCommit` (4892fc6..., tag v1.0.0); `tools/build-mod.ps1`
      checks the csproj against `$FfxvrFhVersion`, and `package-release.ps1` too (Phase 1).
- [x] The .NET 11 SDK on the build PC: `build-mod.ps1` stops without one (`winget install Microsoft.DotNet.SDK.11`), and
      `check-prereqs.ps1` asks for 11.x (Phase 1).
- [ ] `docs/setup.md`'s toolchain table still says .NET SDK 10.0.201 (Phase 2).
- [x] Fahrenheit.Sdk 1.0.0 builds for net11.0 and packs a `.nupkg` / `.snupkg` on every build (#382): build-mod and
      package-release take the managed output only from a `\net11.0\` folder (`Get-FfxvrManagedBuilds` in `paths.ps1`), and
      never deploy or ship a NuGet package (Phase 1).
- [x] `Actor.chr_name` is `byte*` in 1.0.0 (it was `char*`): our name helpers take `byte*` (Phase 1).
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
- [ ] The version policy (`paths.ps1` `Get-FfxvrFhInfo`'s Tested, check-setup's Version row): any signed 1.0.x, and an
      `fh.dll` whose version string carries no commit; today only the exact tested commit counts as tested (Phase 2).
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
- [x] #414 also means our init hooks are applied before Fahrenheit's, and Fahrenheit stops at the first one that fails, so
      one failure of ours would leave Fahrenheit's own hooks out, its D3D11 set-up and so its overlay (F7, F8) included.
      The hook guard (`src/managed/hook_guard.cs`) checks each target's first bytes before queueing it: against the
      prologue in `docs/exe-analysis.md` section 26 where there is one; otherwise it refuses only a ret (C3 / C2) and
      warns about a jump or int3 already there. About 4 s after init a timer thread (not the overlay, which may never
      come up) checks that each target starts with a jump, once more 8 s later if not, and names any that does not in the
      FFX VR log and `ffxvr_diag.log`; the F8 red line is only a second signal (Phase 1). Most targets have no exact
      prologue on record yet: the launch log's `hook guard:` line lists their first bytes, to pin them later.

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
