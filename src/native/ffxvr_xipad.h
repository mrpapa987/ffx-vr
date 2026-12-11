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
    "the game already has an XInput pad object (a real pad, or a Steam Input one), and so a slot-0 pad: the Quest controllers are merged into it",
    "the game's input is not set up yet (no DirectInput object)",
    "the game's XInputGetState import is not hooked (the Quest controllers could not reach a pad object)",
    "waiting for the Quest controllers (the VR pad off, the headset off, or no controller input yet)",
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

}  // namespace xip
