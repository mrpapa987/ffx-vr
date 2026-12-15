// ffxvr_xipad.h: xipad (11 Dec 2026; ABI 78, 0.1.0-alpha.2): the Quest controllers at startup with no PC controller. Pure: no
// Windows, no CRT (it is also built freestanding, 32-bit, by the scratch suite xipad_chk, which runs the patched machine code).
// ffxvr_native.cpp has the two stubs, the add and the patch (ffxvr_xipad_patch); the addresses are the owner's FFX.exe's (image
// base 0x400000, loaded elsewhere: every absolute operand below is rebased, a call's rel32 is not).
//
// The mod hands the Quest controllers to the game inside its XInputGetState import (xi_get_state_hook, pad 0). The game calls
// XInputGetState from one place only, the poll of its XInput device object (0x62DBA0, vtable 0xB3FF9C slot 5; the call at
// 0x62DBCB with the object's slot, +0x3B0), and such an object is made only by 0x6240E0, the joystick / gamepad branch of both
// DirectInput EnumDevices callbacks (0x623330 at startup, from 0x624350; 0x624D40 when the window proc saw WM_DEVICECHANGE with
// DBT_DEVICEARRIVAL, flag 0xCC9CD0, from the input update 0x625770), and only when 0x6244F0 (the WMI "IsXInputDevice" test of the
// instance's guidProduct, the call at 0x624167) says yes. With no XInput pad attached when the game enumerates there is no such
// object, so XInputGetState is never called and the Quest controllers never reach the game; a real pad switched on makes the
// game enumerate again and leaves an object for slot 0 that lives to the end (switching the pad off only makes its poll fail).
// Nothing is ever taken out of the device list (head / sentinel 0xC30FA8) before shutdown (0x625680), and the XInput count
// (0xCCA30C, the next object's slot) only grows.
//
// The fix adds that object the game's own way when the game has none: the input update's call in the main loop (0x62F350, call
// 0x62E340) goes through a stub that, after the update, passes 0x6240E0 a DIDEVICEINSTANCEA of ours (make_instance) once the VR
// pad is live and the game's XInput count is still 0; the IsXInputDevice call (0x624167) goes through a stub that says yes for
// our guidProduct and asks the game's own test for every other device. The game then makes, logs, links and counts the object
// as for a real pad (slot 0), and its next poll calls XInputGetState(0), where the import hook merges the Quest controllers.
#pragma once
#include <cstddef>
#include <cstdint>

namespace xip {

constexpr uint32_t k_image = 0x400000;        // the exe's preferred base (the addresses below)
constexpr uint32_t k_input_site = 0x62F350;   // the main loop's call of the input update: E8 <rel32 to 0x62E340>
constexpr uint32_t k_input_fn = 0x62E340;     // the input update (0x625770, Phyre's PInput update, then 0x62E040); returns 0 or 9 in eax
constexpr uint32_t k_input_ctx = 0x62F34A;    // the 20 bytes checked: fstp qword [0xCC9D00]; call 0x62E340; test eax,eax; jne +0x19; mov eax,[0xCC9CD8]
constexpr uint32_t k_isxi_site = 0x624167;    // in 0x6240E0: E8 <rel32 to 0x6244F0>, IsXInputDevice(&instance->guidProduct), cdecl, bool in al
constexpr uint32_t k_isxi_fn = 0x6244F0;
constexpr uint32_t k_isxi_ctx = 0x624160;     // the 30 bytes checked: mov ebx,[ebp+8]; lea eax,[ebx+0x14]; push eax; call; add esp,4; test al,al;
                                              // je 0x62425D; cmp dword [0xCCA30C],4
constexpr uint32_t k_add_fn = 0x6240E0;       // the callbacks' joystick-class branch: cdecl (const DIDEVICEINSTANCEA*); the duplicate test (the
                                              // first 18 type-2 objects' guidInstance at +0x130), the XInput test, then the object
constexpr uint32_t k_xi_count = 0xCCA30C;     // XInput objects made so far (the next one's slot; none made at 4 or more)
constexpr uint32_t k_dinput = 0xCC9CD4;       // the game's IDirectInput8A* (0 until 0x624350, the input init, ran)
constexpr uint32_t k_list = 0xC30FA8;         // the device list's sentinel: +0 the first node, +4 the last (a node is an object's +4)
constexpr uint32_t k_xi_vtable = 0xB3FF9C;    // PInputDevicePadXInput's vtable (slot 1 0x628220: type 2, a pad; slot 5 the poll)
constexpr uint32_t k_fstp_abs = 0xCC9D00, k_mov_abs = 0xCC9CD8;   // the input site's two rebased operands
constexpr uint32_t k_obj_slot = 0x3B0;        // an XInput object's slot (its XInputGetState index)
constexpr uint32_t k_obj_inst = 0x12C;        // its copy of the DIDEVICEINSTANCEA (0x91 dwords, 0x6241FE..0x62420B)
constexpr uint32_t k_xi_vtable_di = 0xB3FF80; // the DirectInput pad object's vtable (its slot 1 is 0x628220 too: a pad)
constexpr int k_input_ctx_n = 20, k_isxi_ctx_n = 30, k_inst_n = 0x244, k_list_max = 64;

inline uint32_t rd32(const uint8_t* p) { return uint32_t(p[0]) | uint32_t(p[1]) << 8 | uint32_t(p[2]) << 16 | uint32_t(p[3]) << 24; }
inline void wr32(uint8_t* p, uint32_t v) { p[0] = uint8_t(v); p[1] = uint8_t(v >> 8); p[2] = uint8_t(v >> 16); p[3] = uint8_t(v >> 24); }
/// The rel32 of a call at site (its run-time address) to to.
inline uint32_t rel32(uint32_t site, uint32_t to) { return to - (site + 5u); }

/// The input site's bytes at k_input_ctx (b: 20 bytes) for an image loaded at base: DD 1D <0xCC9D00, rebased>, E8 <rel32 to
/// 0x62E340>, 85 C0 75 19, A1 <0xCC9CD8, rebased>. (Review M1: the mod's limiter probe patches the same call; when it got there
/// first, the call goes to gt_frame_call and xipad chains behind it: input_site_frame_ok and the target.)
inline bool input_site_frame_ok(const uint8_t* b, uint32_t base) {   // all but the call's target
    if (b[0] != 0xDD || b[1] != 0x1D || rd32(b + 2) != base + (k_fstp_abs - k_image)) return false;
    if (b[6] != 0xE8) return false;
    if (b[11] != 0x85 || b[12] != 0xC0 || b[13] != 0x75 || b[14] != 0x19) return false;
    return b[15] == 0xA1 && rd32(b + 16) == base + (k_mov_abs - k_image);
}
inline bool input_site_ok(const uint8_t* b, uint32_t base) { return input_site_frame_ok(b, base) && rd32(b + 7) == rel32(k_input_site, k_input_fn); }
/// The input call's current target for an image at base (b: the 20 bytes at k_input_ctx).
inline uint32_t input_site_target(const uint8_t* b, uint32_t base) { return base + (k_input_site - k_image) + 5u + rd32(b + 7); }
/// The IsXInputDevice site's bytes at k_isxi_ctx (b: 30 bytes): 8B 5D 08 8D 43 14 50, E8 <rel32 to 0x6244F0>, 83 C4 04 84 C0,
/// 0F 84 <rel32 to 0x62425D>, 83 3D <0xCCA30C, rebased> 04.
inline bool isxi_site_ok(const uint8_t* b, uint32_t base) {
    static const uint8_t head[7] = { 0x8B, 0x5D, 0x08, 0x8D, 0x43, 0x14, 0x50 }, mid[7] = { 0x83, 0xC4, 0x04, 0x84, 0xC0, 0x0F, 0x84 };
    for (int i = 0; i < 7; ++i) if (b[i] != head[i] || b[12 + i] != mid[i]) return false;
    if (b[7] != 0xE8 || rd32(b + 8) != rel32(k_isxi_site, k_isxi_fn)) return false;
    if (rd32(b + 19) != 0x62425Du - (k_isxi_ctx + 23u)) return false;
    return b[23] == 0x83 && b[24] == 0x3D && rd32(b + 25) == base + (k_xi_count - k_image) && b[29] == 0x04;
}

/// Our device's GUIDs as they lie in memory: readable in a dump, and never a real one (a HID device's guidProduct ends in
/// "PIDVID"; the WMI test is never asked about ours).
constexpr uint8_t k_guid_instance[16] = { 'F', 'F', 'X', 'V', 'R', ' ', 'p', 'a', 'd', ' ', 'i', 'n', 's', 't', 0x00, 0x01 };
constexpr uint8_t k_guid_product[16]  = { 'F', 'F', 'X', 'V', 'R', ' ', 'p', 'a', 'd', ' ', 'p', 'r', 'o', 'd', 0x00, 0x01 };
constexpr uint32_t k_devtype = 0x00010215;     // DI8DEVTYPE_GAMEPAD (0x15) | DI8DEVTYPEGAMEPAD_STANDARD << 8 | DIDEVTYPE_HID
constexpr char k_name[] = "FFX VR controllers";
inline bool guid_is(const uint8_t* g, const uint8_t* want) {
    if (g == nullptr) return false;
    for (int i = 0; i < 16; ++i) if (g[i] != want[i]) return false;
    return true;
}
/// The IsXInputDevice stub's rule: yes for our guidProduct only (everything else goes on to the game's own test).
inline bool is_ours(const uint8_t* guid_product) { return guid_is(guid_product, k_guid_product); }
/// Our DIDEVICEINSTANCEA (p: k_inst_n bytes): dwSize, guidInstance (+4), guidProduct (+0x14), dwDevType (+0x24), the instance
/// and product names (+0x28, +0x12C; 260 bytes each), guidFFDriver none (+0x230), HID usage page 1 / usage 5, a gamepad (+0x240).
inline void make_instance(uint8_t* p) {
    for (int i = 0; i < k_inst_n; ++i) p[i] = 0;
    wr32(p, static_cast<uint32_t>(k_inst_n));
    for (int i = 0; i < 16; ++i) { p[4 + i] = k_guid_instance[i]; p[0x14 + i] = k_guid_product[i]; }
    wr32(p + 0x24, k_devtype);
    for (int i = 0; k_name[i] != 0; ++i) { p[0x28 + i] = static_cast<uint8_t>(k_name[i]); p[0x12C + i] = static_cast<uint8_t>(k_name[i]); }
    p[0x240] = 1; p[0x242] = 5;
}

/// The import hooks' rules while the game's slot-0 object is ours (review m1-m3). Asking XInput about an absent pad costs
/// 0.5-4 ms a call (the old right-stick probe's measure), and every pad object of the game's calls XInputGetState and then
/// XInputSetState on its slot every frame (the poll 0x62DBA0: the get at 0x62DBCB, the set at 0x62DE11). So for each index 0-3:
/// a get asks XInput when the last answer was a pad (ok: then every poll, as before), when it was never asked or a device
/// arrived since (asked false), or when the last ask (at, GetTickCount) is the interval old: k_fast_ms for k_fast_window_ms after
/// a device arrival (the window proc's DBT_DEVICEARRIVAL flag 0xCC9CD0, read by the input stub before the update clears it),
/// k_probe_ms otherwise; any other get is absent without a call. A set goes on to XInput only while the last get of its index
/// found a pad (the rumble is recorded for the Quest haptics before this test). Indexes 4 and up always go on.
constexpr uint32_t k_probe_ms = 10000, k_fast_ms = 250, k_fast_window_ms = 3000;
constexpr uint32_t k_arrival_flag = 0xCC9CD0;  // the window proc's DBT_DEVICEARRIVAL flag (a byte; 0x625770 re-enumerates and clears it)
struct Probe { bool ok, asked; uint32_t at, asks, skipped, set_skipped; };
struct Probes { Probe p[4]; bool arrived; uint32_t arrival_at, arrivals; };
inline uint32_t probe_interval(const Probes& s, uint32_t now) { return s.arrived && now - s.arrival_at < k_fast_window_ms ? k_fast_ms : k_probe_ms; }
/// Before a get of index idx (now: GetTickCount): true = ask XInput; false = answer "not connected" without a call (counted).
inline bool get_should_ask(Probes& s, uint32_t idx, uint32_t now) {
    if (idx >= 4) return true;
    Probe& p = s.p[idx];
    if (p.ok || !p.asked || now - p.at >= probe_interval(s, now)) return true;
    p.skipped++;
    return false;
}
/// After a get that asked XInput: what it answered.
inline void get_answered(Probes& s, uint32_t idx, bool ok, uint32_t now) {
    if (idx >= 4) return;
    Probe& p = s.p[idx];
    p.ok = ok; p.asked = true; p.at = now; p.asks++;
}
/// Before a set of index idx: true = on to XInput (a pad answered the last get there); false = not (counted).
inline bool set_should_forward(Probes& s, uint32_t idx) {
    if (idx >= 4 || s.p[idx].ok) return true;
    s.p[idx].set_skipped++;
    return false;
}
/// The game saw a device arrive: every index is asked at its next get, and fast for a while.
inline void arrival(Probes& s, uint32_t now) {
    for (int i = 0; i < 4; ++i) s.p[i].asked = false;
    s.arrived = true; s.arrival_at = now; s.arrivals++;
}

/// A device object's type as 0x6240E0 / 0x626AA0 read it (vtable slot 1): the pad objects' 0x628220 is mov eax,2; ret. b: the
/// first 6 bytes of the slot's function. Used to count the pad objects ahead of ours (0x626AA0 binds the k-th pad object of the
/// list to the input manager's +0x38 + 4k, and 0x62E040 reads +0x38: the game reads the first pad object only).
inline bool returns_two(const uint8_t* b) { return b[0] == 0xB8 && rd32(b + 1) == 2u && b[5] == 0xC3; }

/// What the input stub does after the game's input update (decide): add our device, or why not. (The input stub runs only once
/// both sites are patched, the IsXInputDevice site first, so there is no "not patched" case here: review n3.)
enum Why { W_ADD = 0, W_REAL, W_NO_INPUT, W_NO_HOOK, W_NOT_LIVE, W_N };
constexpr const char* k_why[W_N] = {
    "adding it",
    "the game already has an XInput pad object (a real pad, or a Steam Input one), and so a slot-0 pad: the VR controllers are merged into it",
    "the game's input is not set up yet (no DirectInput object)",
    "the game's XInputGetState import is not hooked (the VR controllers could not reach a pad object)",
    "waiting for the VR controllers (the VR pad off, the headset off, or no controller input yet)",
};
/// count: the game's XInput count now; dinput: its DirectInput object exists (the input init ran); hooked: the XInputGetState
/// import is ours; live: the VR pad is on, in a headset session, with input. A count above 0 means a slot-0 object exists for
/// good (nothing is ever removed), so W_REAL is final; the waits are not.
inline int decide(uint32_t count, bool dinput, bool hooked, bool live) {
    if (count != 0) return W_REAL;
    if (!dinput) return W_NO_INPUT;
    if (!hooked) return W_NO_HOOK;
    if (!live) return W_NOT_LIVE;
    return W_ADD;
}

/// The patch's states (each site's): 0 not asked, 1 patched (or, for the input site, chained behind the limiter probe), and why
/// not. Review n3: one text per code.
constexpr const char* state_text(int st) {
    return st == 0 ? "not asked yet" : st == 1 ? "patched" : st == -1 ? "FFX.exe not found" : st == -2 ? "its bytes differ (another exe or another mod)"
         : st == -3 ? "VirtualProtect failed" : st == -5 ? "the DLL could not be pinned" : st == -6 ? "not made: the other site's bytes differ"
         : st == -7 ? "the limiter probe's frame call would not take our stub" : "unknown";
}

// -- issue #4 (15 Dec 2026; ABI 79): the VR controllers first, and the input diagnostics -------------------------------------------
// The report: with a DirectInput game controller registered (a pad without Steam Input, vJoy, a SpaceMouse, a button box), the
// VR controllers did nothing. Every device is one object in one list (k_list; mouse, keyboard, pads, touch, motion), appended
// at the tail as made (0x6201E5), and the input mapper ([[0xCC9CD8] + 0x2B8], App_Frame's ecx at 0x62E385) binds pad slot i
// (mapper +0x38 + 4i, 18 slots) to the list's i-th pad object, DirectInput (vtable 0xB3FF80) or XInput (0xB3FF9C) alike, once:
// PInputMapper_attachPads 0x626AA0 fills only empty slots (0x626B0C) and runs every frame from 0x62E040 (from App_Frame
// 0x62E340, our input stub's callee, and from the async poll 0x42F790 during Lulu's Fury window). The game reads slot 0 only
// (Input_KeyDown 0x629CA0, getStickAxis 0x628470, consumePadButton 0x626960 index the slots afresh each call; the state they
// read is the object's own: its latched button bytes +0x18.. (latchButtons 0x628320 compares each button with its cache +0x28..
// and writes a change to +0x18; consumePadButton 0x626960 clears +0x18; Input_KeyDown 0x629CA0 reads it), its axis mappings
// +0x38..+0x44; the mapper keeps none per slot). So with a DirectInput pad made first at startup, our virtual pad (xipad's add) was binding 1, polled and never
// read. vr_pad_first swaps the two slot pointers once both are bound (two aligned 4-byte stores on the main thread, in the
// input stub after App_Frame): slot 0 ours, our old slot the other one. attachPads never rebinds a filled slot, later arrivals
// take the next empty one, and nothing is removed before Input_Shutdown 0x625680, which deletes through the list (the slots'
// order does not matter there). Not inside Lulu's Fury window (g_AsyncControllerOn 0x133C930: the async thread then runs
// attachPads and reads slot 0; it is set and cleared by the battle code on the main thread, 0x891C7E / 0x891FD8, so the stub
// waits k_quiet_ms after the flag was last seen on, longer than the async thread's pass), and only with our pad idle (no
// button, every stick inside its threshold: no press appears or vanishes in the game's eyes at the swap). Put back when the VR
// pad has not been live for k_restore_ms or vr_pad_first goes to 0 (the same gates). Review m1: with a real XInput pad counted
// at startup (no virtual pad of ours) the VR controllers are merged into its object (XInputGetState index 0, +0x3B0 == 0): that
// object is put first the same way when a DirectInput pad holds slot 0. The object that leaves slot 0 has its two motor bytes
// cleared (review n4: PInputDevicePad_setVibration 0x62CB70 writes +0x58 / +0x59 only through slot 0's object, and the XInput
// poll 0x62DD96 / 0x62DDD4 keeps sending them).
// The keyboard: the game reads its main keyboard bindings only while pad 0 shows no button and its left stick is exactly 0
// after the 0.2 cross deadzone (0x632E35-0x632E5B; a NaN also skips them), so pad 0 held or off-centre blocks them (gate_bits).
constexpr uint32_t k_app = 0xCC9CD8;          // g_PhyreApplication (the app object; 0 before it is made)
constexpr uint32_t k_app_mapper = 0x2B8;      // app +0x2B8: the input mapper
constexpr uint32_t k_map_pads = 0x38;         // mapper +0x38 + 4i: pad slot i (attachPads' binding i)
constexpr int k_pad_slots = 18;               // 0x626B80: cmp ebx,0x12
constexpr uint32_t k_map_kbd = 0x80;          // mapper +0x80: keyboard 0 (Input_KeyHeld 0x629D50; 7 keyboards)
constexpr uint32_t k_kbd_keys = 0x18;         // a keyboard object's mapped keys, 0x100 bytes (KeyHeld: +0x18 + (id - 0x1C))
constexpr uint32_t k_async_on = 0x133C930;    // g_AsyncControllerOn: Lulu's Fury window (the async input thread polls the pads)
constexpr uint32_t k_hwnd = 0xCC9CE8;         // g_hWnd: the game's window (the keyboard's and DirectInput pads' cooperative level)
constexpr uint32_t k_obj_btn = 0x18;          // a pad object's latched buttons, ids 11..26 at +0x18 + (id - 11) (0x629CA0; 0x17-0x1A the d-pad;
                                              // held until consumed: at slot 0 a held, consumed button reads 0)
constexpr uint32_t k_obj_motor = 0x58;        // its two motor bytes +0x58 / +0x59 (setVibration 0x62CB70; the XInput poll sends them)
constexpr uint32_t k_obj_axes = 0x38;         // its 4 axis mappings' pointers (ids 1, 2, 4, 5: left X / Y, right X / Y; 0x626B13-0x626B58)
constexpr uint32_t k_map_value = 0x1C, k_map_thr = 0x18;   // a mapping's value and threshold (floats; the threshold 0.2 from 0x626B5B)
constexpr uint32_t k_obj_devtype = k_obj_inst + 0x24, k_obj_vidpid = k_obj_inst + 0x14, k_obj_name = k_obj_inst + 0x12C;   // the instance's copy
constexpr uint32_t k_vt_mouse = 0xB3FC14, k_vt_kbd = 0xB3FC30, k_vt_touch = 0xB3FC4C, k_vt_motion = 0xB3FC6C;
constexpr uint32_t k_quiet_ms = 500, k_restore_ms = 3000;   // the Fury flag off this long; the VR pad not live this long
constexpr uint32_t k_hold_ms = 2000;          // the diagnostics' holds: logged when they last this long
constexpr int k_name_n = 40;                  // a device's product name as logged (ANSI, printable only)

/// A device object's kind by its vtable (vt_pref: the vtable as at the preferred base).
enum Kind { K_OTHER = 0, K_MOUSE, K_KBD, K_TOUCH, K_MOTION, K_PAD_DI, K_PAD_XI, K_N };
constexpr const char* k_kind[K_N] = { "device", "mouse", "keyboard", "touch", "motion", "DirectInput pad", "XInput pad" };
inline int kind_of(uint32_t vt_pref) {
    return vt_pref == k_vt_mouse ? K_MOUSE : vt_pref == k_vt_kbd ? K_KBD : vt_pref == k_vt_touch ? K_TOUCH : vt_pref == k_vt_motion ? K_MOTION
         : vt_pref == k_xi_vtable_di ? K_PAD_DI : vt_pref == k_xi_vtable ? K_PAD_XI : K_OTHER;
}
inline bool is_pad(int kind) { return kind == K_PAD_DI || kind == K_PAD_XI; }
/// A product name as logged: printable ASCII only (anything else '?'), at most k_name_n - 1 characters, never empty ("?").
inline void clean_name(const uint8_t* in, int n_in, char* out) {
    int k = 0;
    for (int i = 0; i < n_in && k < k_name_n - 1 && in[i] != 0; ++i) out[k++] = (in[i] >= 32 && in[i] < 127 && in[i] != '"') ? static_cast<char>(in[i]) : '?';
    if (k == 0) out[k++] = '?';
    out[k] = 0;
}

/// A pad object as the game reads it: the 16 mapped button bytes and the 4 axis mappings' value and threshold.
struct PadView { uint8_t btn[16]; float ax[4], thr[4]; };
/// Off-centre as the game's cross deadzone sees it: not strictly inside (-thr, thr). A NaN is off-centre (0x632E5B's jp).
inline bool off_centre(float v, float thr) { return !(v < thr && v > -thr); }
/// The keyboard gate (0x632E35): 1 a mapped button byte set, 2 the left stick off-centre. Either blocks the main keyboard keys.
inline int gate_bits(const PadView& p) {
    int g = 0;
    for (int i = 0; i < 16; ++i) if (p.btn[i] != 0) { g |= 1; break; }
    if (off_centre(p.ax[0], p.thr[0]) || off_centre(p.ax[1], p.thr[1])) g |= 2;
    return g;
}
/// No button and every stick inside its threshold: a swap now neither presses nor releases anything in the game's eyes.
inline bool pad_idle(const PadView& p) {
    if (gate_bits(p) != 0) return false;
    return !off_centre(p.ax[2], p.thr[2]) && !off_centre(p.ax[3], p.thr[3]);
}

/// vr_pad_first: the decision, once a frame after App_Frame (the game's main thread). at: our object's pad slot now (-1 not bound).
struct OrderIn { bool enabled, made, live, fury, idle; int at; uint32_t now; };
struct Order {
    bool swapped, dead, quiet_known;
    int at;                     // while swapped: the slot the other pad went to (ours was there)
    uint32_t other;             // while swapped: the other pad object (slot 0's before)
    uint32_t quiet_since, dead_since, swaps, restores, lost, fury_waits;
};
enum OAct { O_NONE = 0, O_SWAP, O_RESTORE, O_LOST };
/// O_SWAP: put ours at slot 0 (it is bound at `at` > 0); O_RESTORE: put the game's order back; O_LOST: the slots are not as we
/// left them (never by the game's own code: nothing rebinds a filled slot), so we forget the swap and write nothing.
inline int order_decide(Order& s, const OrderIn& in) {
    if (in.fury || !s.quiet_known) { if (in.fury && s.quiet_known) s.fury_waits++; s.quiet_since = in.now; s.quiet_known = true; }
    if (in.live) s.dead = false;
    else if (!s.dead) { s.dead = true; s.dead_since = in.now; }
    if (s.swapped && in.at != 0) { s.swapped = false; s.lost++; return O_LOST; }
    if (in.fury || in.now - s.quiet_since < k_quiet_ms || !in.idle) return O_NONE;
    if (!s.swapped) return in.enabled && in.made && in.live && in.at > 0 ? O_SWAP : O_NONE;
    const bool back = !in.enabled || !in.made || (s.dead && in.now - s.dead_since >= k_restore_ms);
    return back ? O_RESTORE : O_NONE;
}
/// The swap or the restore through cas(i, expect, want) (stores want at slot i only when it holds expect; returns what it held):
/// the mapper's slots in the game (interlocked), a plain array in the tests. Each store checked; a half-made swap is undone.
/// SWAP: slot 0 holds other, slot at holds ours. RESTORE: slot 0 holds ours, slot s.at holds s.other. Returns true when done.
template <class Cas> inline bool order_apply(Order& s, int act, int at, uint32_t ours, uint32_t other, Cas&& cas) {
    if (act == O_SWAP) {
        if (s.swapped || at <= 0 || at >= k_pad_slots || other == 0 || ours == 0 || other == ours) return false;
        if (cas(0, other, ours) != other) return false;
        if (cas(at, ours, other) != ours) { cas(0, ours, other); return false; }
        s.swapped = true; s.at = at; s.other = other; s.swaps++;
        return true;
    }
    if (act == O_RESTORE) {
        if (!s.swapped) return false;
        s.swapped = false;
        if (cas(0, ours, s.other) != ours) { s.lost++; return false; }
        if (cas(s.at, s.other, ours) != s.other) { cas(0, s.other, ours); s.lost++; return false; }
        s.restores++;
        return true;
    }
    return false;
}
/// Our object's slot among the mapper's (-1: not bound yet).
inline int slot_of(const uint32_t* slots, uint32_t obj) {
    if (obj == 0) return -1;
    for (int i = 0; i < k_pad_slots; ++i) if (slots[i] == obj) return i;
    return -1;
}

/// A diagnostic hold (the keyboard gate, the game window not in front): 1 = log its start (on for `after` ms and report, the
/// first time in this hold, while fewer than max lines were logged), 2 = log the end of a hold whose start was logged, 0 nothing.
struct Hold { bool on, logged; uint32_t since, holds, lines; };
inline int hold_tick(Hold& h, bool cond, uint32_t now, uint32_t after, bool report, uint32_t max_lines) {
    if (!cond) {
        const bool was = h.on && h.logged;
        h.on = false; h.logged = false;
        return was ? 2 : 0;
    }
    if (!h.on) { h.on = true; h.logged = false; h.since = now; h.holds++; }
    if (!h.logged && report && now - h.since >= after && h.lines < max_lines) { h.logged = true; h.lines++; return 1; }
    return 0;
}

}  // namespace xip
