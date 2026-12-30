# What FFX VR patches directly (outside Fahrenheit's hooks)

FFX VR runs as the Fahrenheit mod `ffxvr` (`<game folder>\fahrenheit\mods\ffxvr\`). Most of what it does goes through
Fahrenheit's hook API (about 25 game functions, 14 Direct3D 11 context functions, `ExitProcess`). The 23 changes below
(29 places written) are made by FFX VR's native DLL (`ffxvr_native.dll`) itself: small code patches in `FFX.exe`, three
import slots, five Direct3D 11 vtable slots and, for developers only, one ntdll entry. This page is for other mod authors
and for anyone tracking down a conflict. Checked against the code in December 2026 (FFX VR 0.2.0-alpha.2, Fahrenheit
1.0.0; the patches are the same in 0.3.0-alpha.1, and Fahrenheit 1.1.0's changes are below); `docs/exe-analysis.md` has
the background on each address.

**Conventions.** Addresses are `FFX.exe` virtual addresses at its preferred base 0x400000 (Fahrenheit's `FhUtil` offset
is the address minus 0x400000); the game is loaded elsewhere, and every address and absolute operand is rebased at run
time. `E8 <rel32 to X>` is a 5-byte `call X`; "rel32 only" means the `E8` stays and only its 4-byte target changes.
**Every code patch checks the bytes it expects first** (the call's target, and for most also the instructions around it)
and leaves the site alone if they differ, with a line in `ffxvr_diag.log` (in Fahrenheit's session folder,
`<game folder>\fahrenheit\logs\<session>\`). Import and vtable slots are not checked: whatever they held is kept and
called (chained). Everything a patch points at stays in memory for the whole process (the DLL is pinned by the call-site
patches and never unloaded; the generated stubs have pages of their own), so a thread inside one is never left stranded.

**When.** *Init*: FFX VR's module `init`, before the game's entry point runs (no game code is running). *First frames*:
once Fahrenheit's ImGui Direct3D 11 backend is up, from FFX VR's ImGui callback inside Fahrenheit's Present hook (the
render thread). *Live*: whenever the setting changes in F8 (the render thread). The game's main thread runs the game
logic and records the draws; the render thread ("PhyreEngineRenderThread") runs the command lists and Present.

## The table

| # | What it is for | Where | Original -> replacement | When (thread) | Restored? | Turned off by |
|---|---|---|---|---|---|---|
| 1 | VR controllers at startup with no PC controller: a virtual XInput pad for the game's slot 0 (xipad) | 0x62F350, the main loop's call of the input update 0x62E340 | `E8 <rel32 to 0x62E340>` -> to our stub, rel32 only (one interlocked 4-byte store); the 20 bytes from 0x62F34A checked | init | no (stub calls 0x62E340) | none (always; `vr_pad_first` only changes what it does) |
| 2 | xipad: "yes, an XInput device" for our virtual pad's GUID only | 0x624167 in 0x6240E0, the call of 0x6244F0 (IsXInputDevice by WMI) | `E8 <rel32 to 0x6244F0>` -> to our stub, rel32 only; 30 bytes from 0x624160 checked | init | no | none (with #1) |
| 3 | The `cpu:` line's frame timing (limiter probe) | 0x62F350 again (the same call as #1) | the call's aligned 8 bytes, one `lock cmpxchg8b`: `E8` -> our frame call, which calls what was there (xipad's stub, then 0x62E340) | armed at the first frames (render thread); written by the game's main thread inside its limiter's `Sleep` (#4) | no; 0 stops the recording | F8 > Developer, "time the game's frame limiter"; ini `limiter_probe=0` (at launch: never patched) |
| 4 | The limiter probe: times the frame limiter's `Sleep` (the call at 0x62F3BB; every other caller passes straight through) | `FFX.exe`'s import slot of `kernel32!Sleep` (0xB0C100) | slot -> our function (one interlocked exchange), which calls the old value | first frames (render thread) | no | as #3 |
| 5 | Resolution crash fix: the Esc menu's resolution label never writes past its 12-byte buffer (a Resolution the display does not list ended the game at the title) | 0x6FCCFD in 0x6FCCA0, `call [sprintf import]` | `FF 15 <slot 0xB0C3DC>` -> `E8 <rel32 to stub> 90`; 18 bytes from 0x6FCCF7 checked | init (the menu does not exist yet) | no | none |
| 6 | Resolution fix: the video page's apply ignores a resolution choice outside the menu's list | 0x6FF2C3 in 0x6FF290 | 18 bytes `8B 3E 8B 83 D8 00 00 00 3B F8 0F 95 C1 88 4D EA 3B F8` -> `56 53 E8 <rel32 to stub>` + the game's own `mov edi,[esi]; cmp edi,eax; setne cl; mov [ebp-0x16],cl` + `90`; 26 bytes checked | init | no | none |
| 7 | Hide the game's Bushido input row while FFX VR's targets show | 0x89B411 in the battle UI 0x89B360, the call of 0x892740 | `E8 <rel32 to 0x892740>` -> our stub, rel32 only. (0x892740 also gets a Fahrenheit hook, through the API) | init, only while no battle UI exists (`[0x133C948]` = 0) | no (the stub decides each call) | F8 > Overdrives > Bushido targets, "Hide the game's Bushido row"; ini `od_targets_hide2d=0` (next launch) |
| 8 | Hide the game's Swordplay bar while FFX VR's bar shows | 0x89B416, the call of 0x897240 | as #7, to our stub | init (as #7) | no | F8 > Overdrives > Gestures, "Hide the game's Swordplay bar"; ini `od_bar_hide2d=0` (unpatched from the next launch; the stub's decision is live) |
| 9 | Hide the game's Fury window while FFX VR's countdown shows | 0x89B41B, the call of 0x895660 | as #7, to our stub | init (as #7) | no | F8 > Overdrives > Gestures, "Hide the game's Fury window"; ini `od_fury_hide2d=0` (as #8) |
| 10 | Hide the limit window's plates with #8 / #9 | 0x89B3B8, the call of TODrawLimitBG 0x8A1CE0 (found by a scan of 0x89B360..0x89B411: exactly one such call, between the scissor call and the first sequence draw) | as #7, to our stub (Lulu's rule chained behind it through a pointer) | init, with #8 or #9 | no | with #8 and #9 (both off at launch: not patched) |
| 11 | Leave the windows' held frame scenes (btidu, bauro, blulu) out of the battle UI's two scene draws | 0x89B3C3 and 0x89B513, the calls of TOSeqDraw 0x8AE2F0 (its first 16 bytes and slot table checked) | 2 x as #7, to our stub | init, with #7, #8 or #9 | no | F8 > Overdrives > Gestures, "and the window's frame scene"; ini `od_hide2d_scenes=0` (live; the patch stays and passes every call through) |
| 12 | Never hide distant characters: no distance cull in Ch_VisibleTest 0x82E220 | 0x82E32A and 0x82E378 | `75 1C` -> `EB 1C` (jne -> jmp); `74 B2` -> `66 90` (je -> one 2-byte nop). Each in one aligned 8-byte `lock cmpxchg8b` (below) | first frames, then live (render thread) | yes, live, the same way | F8 > View > Graphics & performance, "Never hide distant characters (no pop-in)"; ini `cull_dist=0`. Per patch: F8 > Developer > Rendering > Culling (code patches) |
| 13 | Never hide characters outside the game camera's view (model parts' frustum test 0x6603C0) | 0x6603D1 | `75 1B` -> `EB 1B`, as #12 | as #12 | yes | as #12 (`cull_dist`) |
| 14 | Draw the whole scene: the node-vs-frustum test returns "visible" | 0x663CC0 (entry; thiscall, `ret 4`) | entry `55 8B EC 81 EC <imm32>` checked; the 5 bytes at +3 (the `sub esp` up to its imm32's third byte) -> `E9 <rel32 to stub>`; the stub is `pop ebp; mov al,1; ret 4`. One aligned 8-byte `lock cmpxchg8b` | first frames, then live (render thread) | yes, live: the 5 bytes as they were read | F8 > View > Graphics & performance, "Draw the whole scene (fixes edge pop-in; costs GPU)"; ini `cull_scene=0`. Per patch: as #12 |
| 15 | Draw the whole scene: every bounding test passes | 0x663A30 (entry; thiscall, `ret 4`; also called directly by other node lists) | as #14 | as #14 | yes | as #14 (`cull_scene`) |
| 16 | Shadow pool guard: a null from the shadow mesh pool skips that shadow for one frame instead of crashing (Calm Lands) | 0x6D16F5 and 0x6D14AA, the calls of GetASpareGradMeshInstance 0x6CC980 | `E8 86 B2 FF FF` / `E8 D1 B4 FF FF` -> to generated code, rel32 only; the loop tails, default paths and 0x6CC980's prologue checked | once, the first job join (a Fahrenheit hook on 0xA44B30): the game's main thread, which is the only thread that runs those sites | no | none |
| 17 | Shadow budget: far characters stop asking for a shadow once the pass has enough | 0x82F4BE in Ch_DrawMain, the call of 0x830240 | `E8 7D 0D 00 00` -> to our gate, rel32 only; 12 bytes from 0x82F4BD checked | as #16 | no | ini `shadow_near=0` (F8 > Developer): the gate passes every call through; it applies only while `cull_dist` is on |
| 18 | Stick reprojection's extra frames and the loading keepalive (render thread) | 0x616060 in the render loop 0x616010, the call of PEvent::wait 0x4302A0 | `E8 <rel32 to 0x4302A0>` -> our wait, in the call's aligned 8 bytes, one `lock cmpxchg8b`; the loop's prologue and the instructions around the call checked | when stick reprojection first arms in the headset (render thread) | no; disarmed when off | F8 > Controls > Turning, "Extra-smooth stick turning (headset rate)"; ini `stick_reproject=0` with `keepalive=0` (both 0 from launch: never patched) |
| 19 | VR controllers as the game's pad: the VR pad merged into pad 0 | `FFX.exe`'s import slot of `XInputGetState` | slot -> our function, which calls the old value | first frames (render thread) | only if FFX VR's start fails | none (the slot stays; F8 > Controls > Controllers, "Use the VR controllers as the gamepad", `vrpad=0`, stops the merge) |
| 20 | The game's rumble on the controllers' haptics (and the developer's rumble log) | `FFX.exe`'s import slot of `XInputSetState` | slot -> our function, which calls the old value | first frames when on, or when switched on later | no | F8 > Controls > Controllers, "Controller rumble"; ini `haptics=0` (with `diag_build7=0`: never installed) |
| 21 | Developer only: names the caller of every low-2 GB memory reservation | `ntdll!NtAllocateVirtualMemory` entry | `B8 <imm32>` (mov eax, the system call number) -> `E9 <rel32 to hook>` in its aligned 8 bytes, one `lock cmpxchg8b`; a trampoline replays the `mov` | init, only with the setting | no | ini `diag_va_log` (default 0; F8 > Developer, next launch) |
| 22 | Camera capture, UI streams, per-draw work | the game's Direct3D 11 immediate context's vtable, slots 7, 14, 15 (VSSetConstantBuffers, Map, Unmap) | slot -> our function, which calls the old value. The vtable belongs to `d3d11.dll`'s context class, so every caller through it (Fahrenheit's ImGui backend, overlays) passes our functions | first frames (render thread) | only if FFX VR's start fails | none |
| 23 | Constant-buffer tracking, the MSAA override | the game's Direct3D 11 device's vtable, slots 3 and 5 (CreateBuffer, CreateTexture2D) | as #22 | first frames (render thread) | only if FFX VR's start fails | none (`msaa=0` makes CreateTexture2D's override pass through) |

Count: 23 changes, 29 places (#11, #12 and #16 write two each, #22 three, #23 two). Not counted, because nothing is
changed: the DLL-load notification FFX VR registers, the C runtime's last-words handlers (developer only), the OpenXR
entry points (fetched with `xrGetInstanceProcAddr`, never hooked). FFX VR never calls MinHook itself and never uses
`WriteProcessMemory`.

**The live ones (#12-#15) are written safely while the game runs** (since 0.2.0-alpha.2). Each write fits inside one
aligned 8-byte block and is one `lock cmpxchg8b` that writes the block's other bytes back as they were, followed by
`FlushInstructionCache`. The bytes are chosen so that no instruction starts inside the changed bytes, before or after
the write: a thread stopped there always resumes on a whole instruction of one version or the other, both when the
patch goes on and when it comes off. That is why #12 uses the 2-byte nop `66 90` and why #14 / #15 keep the entry's
`push ebp; mov ebp,esp` and jump from +3 (`src/native/ffxvr_codepatch.h` has the reasoning; `tests/codepatch` checks it
on the bytes). The other code patches are made once, either before any game code runs (init), or by the only thread
that runs that code (#16, #17, #3), or as one aligned 8-byte exchange (#3, #18, #21).

## Fahrenheit's own hooks touch none of these

Fahrenheit 1.0.0's runtime hooks (every `.hook(` call in its `src/runtime/*.cs`, addresses in `src/core/call.cs` and
`src/core/ffx/`): Sg_MainLoop 0x820AE0, the PInput update 0x625770, the file loader's functions (PStreamFile,
BigFileStream, ClusterManager), the opening screen, the magic DLL load and unload, the malloc pool and its
VirtualAlloc wrapper, the print functions, the save functions, the message cue, the CD file size checks,
AtelSetEventJump2, `D3D11CreateDeviceAndSwapChain`, and IDXGISwapChain Present and ResizeBuffers (their function bodies,
from the swapchain's vtable). It also subclasses the game window. All of them are function entries hooked with MinHook;
none is one of the 29 places above, and Fahrenheit does not hook XInput, the Direct3D 11 context or device vtables,
ntdll or `Sleep`. The nearest contact: the input update 0x62E340, whose call #1 and #3 redirect, calls Fahrenheit's
hooked 0x625770, which therefore runs inside our stub.

**Fahrenheit 1.1.0** (the recommended release from FFX VR 0.3.0-alpha.1 on) changes that list, and still touches none of
the 29 places: its file loader no longer hooks the path functions `ClusterManager::loadPCluster` 0x69B940,
`getPClusterByName` 0x69B4B0 and `fiosUnifyFilename` 0x679820 (#444), so FFX VR's own `loadPCluster` detour is the only
hook there; it adds `LocalizationManager::Initialize` 0x6DB090 (#466); and while its F7 screen is open its Sg_MainLoop
hook skips the game's main loop and it calls the game's FMV pause toggle 0x6DA4B0 and the voice and SFX pause functions
0x67A750 / 0x67A380 (called, not hooked; #467).

One difference from a Fahrenheit hook: a call-site patch (#1, #2, #7-#11, #16-#18) calls the callee's address itself,
so it runs outside any Fahrenheit hook another mod puts on that callee, whatever the load order. A Fahrenheit hook on
the callee still runs when our stub calls it.

## Other tools near these places

- **FFX-60fps** (checked against its source): no row writes any of the 29 places. Nearby: SMOOTH-002 re-points
  Sg_MainLoop's two calls of Ch_DrawMain (which contains #17 and calls Ch_VisibleTest, #12) to a wrapper; SMOOTH-003's
  cloth hold hooks the entry of 0x82E390, 0x16 bytes after #12's 0x82E378; RATE-001, PERF-001 and DIAG-HANGDUMP read the
  main loop 0x62EE50 (the function holding #1 / #3) by signature at 0x62F30C and 0x62F359, and RATE-001 changes the
  limiter's period constant, which the limiter probe (#3) reads; DIAG-FRAMETIME (a diagnostic row, off by default)
  hooks `kernel32!Sleep` itself, which our import slot (#4) calls; its VSYNC row hooks IDXGISwapChain Present, as
  Fahrenheit does. UI-BTLL1 patches a call at 0x89C9FA in another battle UI function (0x89C900), not in 0x89B360.
- **RivaTuner (RTSS), Special K, ReShade** hook Direct3D too (usually Present and the device or context functions, as
  vtable slots or inline). With #22 and #23 in place, a tool that later rewrites the same vtable slot without calling
  the old value would cut FFX VR's hooks out; one that inline-hooks the function bodies runs behind ours. Fahrenheit's
  compatibility guide asks for RTSS's "Use Microsoft Detours API hooking" and Special K's `UseCrashHandler` off
  (README, "Other tools").

## Turning them off

The "Turned off by" column has the settings (F8, or the key in FFX VR's settings, `<game
folder>\fahrenheit\state\global\ffxvr\FFXVR.FFXVRModule`, edited with the game closed). Rows marked "none" have no
switch: they are part of how FFX VR starts (#1, #2, #19, #22, #23) or fix a crash (#5, #6, #16). To run the game with
none of them, take `ffxvr` out of `<game folder>\fahrenheit\mods\loadorder` (or untick FFX VR in Fahrenheit's mod
manager): nothing of FFX VR is loaded then.

Each patch says in `ffxvr_diag.log` whether it went in, at which address and, if not, which bytes it found
(`xipad:`, `res:`, `odt:`, `odb:`, `odf:`, `patch ...`, `shadow pool:`, `sr:`, `timer:`, `xinput hook:` lines). If
your mod patches one of these places too: patch the game's bytes and check for ours (an `E8` / `E9` whose target is
outside `FFX.exe`) before writing, as FFX VR does for yours; and please tell us in this repository's Issues.
