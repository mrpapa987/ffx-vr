// SPDX-License-Identifier: MIT
// ffxvr_pad.h -- the Quest controllers as a gamepad, pure logic (Quest-only controls, 5 Nov 2026; design-notes "Quest
// controllers only"). No Windows types beyond a local POD copy of XINPUT_GAMEPAD, no logging, no allocation. Used by
// ffxvr_native.cpp in three places: vrpad_apply (the game's XInputGetState import, the input thread), the ImGui feed
// (Fahrenheit's ImGui XInput DLL, the render thread) and gesture_tick (the quick-squeeze grips, the render thread). A unit
// test drives all of it with synthetic values.
//
//   compose / merge   the VR pad's XInput state, ORed / max-merged into the real pad (the mapping vrpad_apply always had)
//   imgui_*           which buttons the ImGui feed passes (no Start / Back by default), the buttons held when it opens
//   walk_why          the walk gate: the first-person stick remap only while the player can walk (raw in battle and menus)
//   grip_step         quick squeeze of a grip = LB / RB, a held grip stays the grab / the chord modifier
//   ShQueue           the quick squeezes waiting for the input thread's press slot
//   CinemaGrab        the 3D cinema screen's grab: one hand + its stick = the distance, both hands = the width (cinema-grab)
#pragma once
#include <cmath>
#include <cstdint>

#include "ffxvr_gates.h"   // the game bits (gates::GB_*), the same ones the tap gate reads

namespace pad {

// XInput's button bits (Xinput.h values).
enum : uint16_t {
    DPAD_UP = 0x0001, DPAD_DOWN = 0x0002, DPAD_LEFT = 0x0004, DPAD_RIGHT = 0x0008, START = 0x0010, BACK = 0x0020,
    LTHUMB = 0x0040, RTHUMB = 0x0080, LSHOULDER = 0x0100, RSHOULDER = 0x0200, A = 0x1000, B = 0x2000, X = 0x4000, Y = 0x8000,
};

/// One Touch controller as the pad sees it (the XR layer's XrHand, the fields the mapping uses).
struct Hand { bool primary = false, secondary = false, menu = false, stick_click = false; float trigger = 0.f, squeeze = 0.f; float stick[2] = { 0.f, 0.f }; };
struct In { Hand h[2]; };   // 0 left, 1 right

/// A POD copy of XINPUT_GAMEPAD (the same layout; the native side merges into the real struct through the template).
struct Gamepad { uint16_t wButtons; uint8_t bLeftTrigger, bRightTrigger; int16_t sThumbLX, sThumbLY, sThumbRX, sThumbRY; };

/// What the Quest controllers contribute: buttons, triggers as bytes, the sticks as the raw floats (merge compares the
/// magnitudes in float, exactly as vrpad_apply did before this header).
struct Out { uint16_t buttons = 0; uint8_t lt = 0, rt = 0; float ls[2] = { 0.f, 0.f }, rs[2] = { 0.f, 0.f }; };

inline bool grip_down(float squeeze) { return squeeze > 0.5f; }
/// 0..1 -> 0..255, exactly as vrpad_apply's `(BYTE)(t * 255.f)` did on x86 (MSVC truncates through a 32-bit int, so an
/// out-of-range value wraps: -0.1 -> 231, 1.01 -> 1; NaN and values beyond int32 give 0x80000000, low byte 0). Written
/// without the undefined float-to-byte conversion. Not clamped: the old code did not clamp the triggers (only the sticks).
inline uint8_t trigger_byte(float t) {
    const float f = t * 255.f;
    if (!(f > -2147483648.f && f < 2147483648.f)) return 0;
    return static_cast<uint8_t>(static_cast<uint32_t>(static_cast<int32_t>(f)) & 0xFFu);
}
/// The game's trigger bytes get a deadzone with hysteresis (od-visual review S3): the pad poll 0x62DBA0 counts LT / RT as
/// pressed at any non-zero byte (0x62DCA8 seta), so a finger resting on a Quest trigger (0.004 is byte 1) held L2 / R2 and its
/// noise made edges in every menu's new-press word. A trigger is 0 until its byte reaches k_trig_on (30 / 255, XInput's
/// XINPUT_GAMEPAD_TRIGGER_THRESHOLD) and goes back to 0 below k_trig_off (20); in between the byte passes as it is (nothing in
/// FFX reads the analog value). Per hand, input thread only (vrpad_apply), before the merge; ImGui's feed keeps its own threshold.
constexpr uint8_t k_trig_on = 30, k_trig_off = 20;
struct TrigGate {
    bool on[2] = { false, false };
    void step(uint8_t& lt, uint8_t& rt) {
        uint8_t* t[2] = { &lt, &rt };
        for (int i = 0; i < 2; ++i) {
            if (on[i]) { if (*t[i] < k_trig_off) on[i] = false; }
            else if (*t[i] >= k_trig_on) on[i] = true;
            if (!on[i]) *t[i] = 0;
        }
    }
};
/// -1..1 -> a stick short (vrpad_apply's stick_s).
inline int16_t stick_s(float v) { v = v < -1.f ? -1.f : (v > 1.f ? 1.f : v); return static_cast<int16_t>(v * 32767.f); }

enum { C_VD_MASK = 1 };   // compose flags: both stick clicks (Virtual Desktop's overlay) send neither Back nor R3
inline bool vd_chord(const In& in) { return in.h[0].stick_click && in.h[1].stick_click; }

/// The mapping (vrpad_apply's, unchanged): R A/B = A/B, L X/Y = X/Y, grips = LB/RB (only the ones in grip_pass: 1 left,
/// 2 right), left menu = Start, left stick click = Back, right stick click = R3, triggers = LT/RT, sticks = sticks.
inline Out compose(const In& in, int grip_pass, int flags) {
    const Hand& L = in.h[0]; const Hand& R = in.h[1];
    Out o; uint16_t b = 0;
    if (R.primary) b |= A;
    if (R.secondary) b |= B;
    if (L.primary) b |= X;
    if (L.secondary) b |= Y;
    if (grip_pass & 1) b |= LSHOULDER;
    if (grip_pass & 2) b |= RSHOULDER;
    if (L.menu) b |= START;
    if (L.stick_click) b |= BACK;
    if (R.stick_click) b |= RTHUMB;
    if ((flags & C_VD_MASK) && vd_chord(in)) b = static_cast<uint16_t>(b & ~(BACK | RTHUMB));
    o.buttons = b;
    o.lt = trigger_byte(L.trigger); o.rt = trigger_byte(R.trigger);
    o.ls[0] = L.stick[0]; o.ls[1] = L.stick[1]; o.rs[0] = R.stick[0]; o.rs[1] = R.stick[1];
    return o;
}
/// vd_overlay_mask for the game (input thread): the masking in compose alone would still let the first click through,
/// because the two clicks of the Virtual Desktop chord seldom land in the same poll (Back toggles the battle help window on
/// its press). So each stick click reaches the game delay_ms late, as it was (a click of any length keeps its length); once
/// both are down together neither reaches the game until both are released. Only Back and R3 are delayed.
constexpr uint32_t k_vd_delay_ms = 80;
struct VdGate {
    struct C { bool down = false, live = false; uint32_t t_on = 0, t_off = 0; } c[2];
    bool chord = false;
    /// The clicks to pass now: 1 left (Back), 2 right (R3).
    int step(bool l, bool r, uint32_t now, uint32_t delay_ms = k_vd_delay_ms) {
        const bool in[2] = { l, r };
        if (l && r) { chord = true; c[0].live = c[1].live = false; }
        for (int h = 0; h < 2; ++h) {
            C& k = c[h];
            if (in[h] && !k.down) { k.down = true; if (!chord) { k.live = true; k.t_on = now; } }
            else if (!in[h] && k.down) { k.down = false; k.t_off = now; }
        }
        if (!l && !r) chord = false;
        int out = 0;
        for (int h = 0; h < 2; ++h) {
            C& k = c[h];
            if (!k.live) continue;
            if (static_cast<int32_t>(now - (k.t_on + delay_ms)) < 0) continue;                       // not yet
            if (!k.down && static_cast<int32_t>(now - (k.t_off + delay_ms)) >= 0) { k.live = false; continue; }   // played out
            out |= 1 << h;
        }
        return out;
    }
};

/// The 3D cinema chord (issues-67): right grip + left stick click, at most once per left click. A left click that is at any
/// moment while it is held also the reset chord's (the left grip) or half of Virtual Desktop's both-clicks (the right click)
/// never fires it, even after that is let go. Because the two clicks of Virtual Desktop's chord seldom land in the same poll
/// (VdGate), it fires once the chord has held delay_ms with neither, or when the left click is let go before that (a quick
/// click). `held`: the chord is down now (the caller holds the game's pad back).
struct CinemaChord {
    bool held = false, spoiled = false, fired = false; uint32_t t0 = 0;
    /// true on the one step it fires.
    bool step(bool r_grip, bool l_grip, bool l_click, bool r_click, uint32_t now, uint32_t delay_ms = k_vd_delay_ms) {
        if (!l_click) { const bool f = held && !fired; held = spoiled = fired = false; return f; }
        if (l_grip || r_click) spoiled = true;
        const bool c = r_grip && !spoiled;
        if (c && !held) t0 = now;
        held = c;
        if (c && !fired && static_cast<int32_t>(now - (t0 + delay_ms)) >= 0) { fired = true; return true; }
        return false;
    }
};

/// The grips that are down (1 left, 2 right).
inline int grips_down(const In& in) { return (grip_down(in.h[0].squeeze) ? 1 : 0) | (grip_down(in.h[1].squeeze) ? 2 : 0); }

/// The stick with more deflection wins (the VR stick replaces the pad's only when it is pushed further).
template <class S> inline void merge_stick(S& x, S& y, const float* v) {
    const float m_pad = (float)x * (float)x + (float)y * (float)y, m_vr = (v[0] * v[0] + v[1] * v[1]) * 32767.f * 32767.f;
    if (m_vr > m_pad) { x = static_cast<S>(stick_s(v[0])); y = static_cast<S>(stick_s(v[1])); }
}
/// The VR pad into a real pad state (XINPUT_GAMEPAD or Gamepad): buttons OR, triggers max, sticks by magnitude. A
/// disconnected real pad is a zeroed state (the caller zeroes it).
template <class G> inline void merge(const Out& o, G& g) {
    g.wButtons = static_cast<decltype(g.wButtons)>(g.wButtons | o.buttons);
    if (o.lt > g.bLeftTrigger) g.bLeftTrigger = o.lt;
    if (o.rt > g.bRightTrigger) g.bRightTrigger = o.rt;
    merge_stick(g.sThumbLX, g.sThumbLY, o.ls); merge_stick(g.sThumbRX, g.sThumbRY, o.rs);
}

// -- the ImGui feed (Fahrenheit's save screen) -------------------------------------------------------------------------
enum { IM_OFF = 0, IM_SAVE = 1, IM_ALWAYS = 2 };   // ini imgui_vrpad
/// The feed is on: mode 2 always, mode 1 while Fahrenheit's save / load screen is open (save_state != 0, not CLOSED).
inline bool imgui_feed_on(int mode, uint32_t save_state) { return mode == IM_ALWAYS || (mode == IM_SAVE && save_state != 0); }
/// The buttons ImGui may see from the VR pad: all but Start (Fahrenheit's soft reset: L1 + R1 + Start) and Back, unless
/// mode 2 (the owner's option: then everything, the soft reset included).
inline uint16_t imgui_mask(int mode) { return mode == IM_ALWAYS ? static_cast<uint16_t>(0xFFFF) : static_cast<uint16_t>(~(START | BACK) & 0xFFFF); }
constexpr uint8_t k_trigger_threshold = 30;   // XINPUT_GAMEPAD_TRIGGER_THRESHOLD: what ImGui's backend counts as pressed

/// Buttons (and triggers) already down when the feed opens stay masked until released, per button: the A that picked
/// "Save" on the sphere's menu never becomes a press on the save screen's first slot.
struct HeldMask {
    bool was_on = false; uint16_t held = 0; bool lt = false, rt = false;
    void step(bool on, Out& o) {
        if (!on) { was_on = false; held = 0; lt = rt = false; return; }
        if (!was_on) { was_on = true; held = o.buttons; lt = o.lt > k_trigger_threshold; rt = o.rt > k_trigger_threshold; }
        held = static_cast<uint16_t>(held & o.buttons);
        if (o.lt <= k_trigger_threshold) lt = false;
        if (o.rt <= k_trigger_threshold) rt = false;
        o.buttons = static_cast<uint16_t>(o.buttons & ~held);
        if (lt) o.lt = 0;
        if (rt) o.rt = 0;
    }
};
struct ImguiFeed { HeldMask held; uint32_t calls = 0, merged = 0, masked_at_open = 0; uint32_t last_packet = 0; };

/// One ImGui XInputGetState(0) call. real_ok: the real call succeeded (g holds the real pad; otherwise the caller passes a
/// zeroed g). vr_ok: the VR pad is available (on, the session running, synced). suppress: a mod gesture owns the controllers
/// this frame (the VR pad then contributes nothing). Returns whether the VR pad was merged (then g and packet hold the merged
/// state and the call reports success); false: the feed is off, g and packet are untouched (the call returns what it returned).
/// No movement remap, no tap press, no grip hold-back, no quick squeeze: those are the game's. The grips pass as LB / RB
/// (the save list pages with them).
template <class G> inline bool imgui_apply(ImguiFeed& f, int mode, uint32_t save_state, bool vr_ok, bool suppress, const In& in,
                                           uint32_t vr_packet, bool real_ok, G& g, uint32_t& packet) {
    f.calls++;
    const bool on = vr_ok && imgui_feed_on(mode, save_state);
    Out o;
    if (on) o = compose(in, grips_down(in), C_VD_MASK);   // composed even while suppressed: the held mask must see what is down
    o.buttons = static_cast<uint16_t>(o.buttons & imgui_mask(mode));
    const bool opening = on && !f.held.was_on;
    f.held.step(on, o);
    if (opening) f.masked_at_open = f.held.held;
    if (suppress) o = Out{};   // a chord or a seat grip owns the controllers this frame: ImGui sees them all up
    if (!on) return false;
    merge(o, g);
    packet = (real_ok ? packet : 0u) + vr_packet;
    f.merged++; f.last_packet = packet;
    return true;
}

// -- the walk gate ---------------------------------------------------------------------------------------------------
constexpr uint32_t k_walk_stale_ms = 250;
enum WalkWhy { W_OPEN = 0, W_STALE, W_UNREADABLE, W_BATTLE, W_SPHERE, W_SAVE, W_MENU, W_CHOICE, W_NO_CONTROL, W_N };
static const char* const k_walk_why[W_N] = { "walking (rotated)", "stale: no game state for 250 ms", "game state not readable", "battle",
                                             "sphere grid", "save / load screen", "a field menu", "a choice box", "no player control" };
/// The walk gate's reason (W_OPEN: the stick is rotated with the view, as walking needs). bits: managed's game bits (the tap
/// gate's: gates::GB_*), age_ms: since the last push, have: a push ever arrived. Stale or missing shuts (raw stick, a
/// gamepad's, never a rotated menu). Riding keeps the remap (the stick steers the bird). Blitzball keeps today's behaviour
/// (the remap; its pass / shoot menus are a separate owner test).
inline int walk_why(int bits, uint32_t age_ms, bool have) {
    using namespace gates;
    if (!have || age_ms > k_walk_stale_ms) return W_STALE;
    if (bits & GB_UNREADABLE) return W_UNREADABLE;
    if (bits & GB_BLITZ) return W_OPEN;
    if (bits & GB_BATTLE) return W_BATTLE;
    if (bits & GB_SPHERE) return W_SPHERE;
    if (bits & GB_SAVE) return W_SAVE;
    if (bits & GB_MENU) return W_MENU;
    if (bits & GB_CHOICE) return W_CHOICE;
    if (bits & GB_NO_CONTROL) return W_NO_CONTROL;
    return W_OPEN;
}
inline bool move_walk(int bits, uint32_t age_ms, bool have) { return walk_why(bits, age_ms, have) == W_OPEN; }

// -- quick-squeeze grips -----------------------------------------------------------------------------------------------
enum { G_OFF = 0, G_BATTLE_GRAB = 1, G_ALWAYS = 2 };   // ini grip_lbrb
/// max_move_m / max_turn_deg: the motion a squeeze of full_ms or longer may have; short_move_m / short_turn_deg: one of short_ms
/// or shorter (linear between; grip_limits).
struct GripCfg {
    int mode = G_BATTLE_GRAB; uint32_t tap_ms = 300; float max_move_m = 0.03f, max_turn_deg = 10.f;
    uint32_t short_ms = 130, full_ms = 250; float short_move_m = 0.08f, short_turn_deg = 40.f;
};
/// How far a quick squeeze may move and turn the hand, by its duration el (ms). The squeeze itself moves the controller: on
/// 6 / 7 Nov every squeeze under 130 ms in a grab view was refused (63 ms 3.4 cm, 78 ms 23 deg, 94 ms 7.2 cm, 125 ms 5.5 cm /
/// 36 deg) while the 156-281 ms ones moved 0.5 cm / 9 deg at most. A grab-and-drag needs time to go far, so the limit is
/// 8 cm / 40 deg up to short_ms, the old 3 cm / 10 deg from full_ms, linear between (219 ms 5.3 cm and 297 ms 18.3 cm, both
/// drags in a burst of grabs, stay refused). A short limit below the long one counts as the long one.
inline void grip_limits(const GripCfg& c, uint32_t el, float* move_m, float* turn_deg) {
    const float sm = c.short_move_m > c.max_move_m ? c.short_move_m : c.max_move_m;
    const float sd = c.short_turn_deg > c.max_turn_deg ? c.short_turn_deg : c.max_turn_deg;
    float f;   // 1: the short limits, 0: the long ones
    if (el >= c.full_ms) f = 0.f;
    else if (el <= c.short_ms) f = 1.f;
    else f = static_cast<float>(c.full_ms - el) / static_cast<float>(c.full_ms - c.short_ms);
    if (move_m) *move_m = c.max_move_m + (sm - c.max_move_m) * f;
    if (turn_deg) *turn_deg = c.max_turn_deg + (sd - c.max_turn_deg) * f;
}
inline uint32_t clamp_tap_ms(int ms) { return static_cast<uint32_t>(ms < 150 ? 150 : ms > 500 ? 500 : ms); }
/// A squeeze is deferred (decided at its release) in mode 1 in battle (the grips are the chord modifiers) or in a grab view
/// (the seat / the diorama: the grips are the grab), in mode 2 everywhere; otherwise it goes to the game at once (mode 0:
/// always, today's behaviour). cinema-grab: while the 3D cinema screen is up with its grab on, in every mode (a held grip is
/// the screen's; a quick one is still LB / RB, at its release).
inline bool grip_defers(int mode, bool battle, bool grab_view, bool cinema = false) { return cinema || mode >= G_ALWAYS || (mode == G_BATTLE_GRAB && (battle || grab_view)); }

/// One hand's sample, once a frame (gesture_tick).
struct GripSample {
    bool down = false;                 // the grip squeezed (> 0.5)
    bool pose_ok = false; float p[3] = { 0.f, 0.f, 0.f }, q[4] = { 0.f, 0.f, 0.f, 1.f };   // the grip pose (m; x, y, z, w)
    bool any_click = false;            // either stick click (a chord)
    bool other_down = false;           // the other grip (a two-hand grab)
    bool battle = false, grab_view = false;   // the context now
    bool cinema = false;               // cinema-grab: the 3D cinema screen is up with its grab on (the grips defer: grip_defers)
    bool used = false;                 // ... and this hand's squeeze moved or resized the screen (CinemaGrab::used): no LB / RB
};
enum GripVerdict { GV_NONE = 0, GV_SENT, GV_HELD, GV_CHORD, GV_MOVED, GV_TURNED, GV_TWO, GV_PASSED, GV_LOST, GV_GRAB, GV_N };
static const char* const k_grip_verdict[GV_N] = { "none", "sent", "held (grab / chord modifier)", "chord", "moved", "turned", "two grips",
                                                  "passed to the game at once", "controller lost", "the 3D cinema screen's grab" };
struct GripTap {
    bool down = false, defer = false, grab0 = false, have_pose = false, chord = false, other = false, grabbed = false;
    uint32_t t0 = 0; float p0[3] = { 0.f, 0.f, 0.f }, q0[4] = { 0.f, 0.f, 0.f, 1.f }; float max_d = 0.f, max_deg = 0.f;
    int last = GV_NONE; uint32_t last_ms = 0; float last_d = 0.f, last_deg = 0.f; uint32_t fired = 0, squeezes = 0;
};
enum { GT_PASS = 1, GT_FIRE = 2, GT_RESTORE = 4, GT_BEGIN = 8, GT_END = 16 };
/// The angle between two unit quaternions (degrees, 0..180).
inline float quat_angle_deg(const float* a, const float* b) {
    float d = a[0] * b[0] + a[1] * b[1] + a[2] * b[2] + a[3] * b[3]; d = d < 0.f ? -d : d; if (d > 1.f) d = 1.f;
    return 2.f * std::acos(d) * 57.2957795f;
}
/// One sample. Returns GT_* bits: PASS this grip goes to the game as LB / RB now (also while up: what a new squeeze would
/// do, so the input thread passes it with no frame of delay); BEGIN a squeeze began (snapshot the grab); END it ended; FIRE
/// it was a quick squeeze: send the shoulder once; RESTORE undo the grab's nudge (the squeeze began in a grab view).
/// A quick squeeze: released within tap_ms of the squeeze, the hand moved and turned less than grip_limits allows for its
/// duration from where it was squeezed (the largest seen), no stick click while it was down (no chord), and the other grip
/// never down meanwhile (no two-hand grab), and (cinema-grab) it never moved or resized the 3D cinema screen. A squeeze keeps
/// the kind it began with (passed / deferred) until it is released, so a context change never makes an LB / RB edge the user
/// did not make.
inline int grip_step(GripTap& s, const GripCfg& c, const GripSample& in, uint32_t now) {
    int r = 0;
    if (in.down && !s.down) {
        s.down = true; s.defer = grip_defers(c.mode, in.battle, in.grab_view, in.cinema); s.grab0 = in.grab_view; s.t0 = now;
        s.chord = in.any_click; s.other = in.other_down; s.grabbed = in.used; s.max_d = s.max_deg = 0.f; s.have_pose = in.pose_ok; s.squeezes++;
        if (in.pose_ok) for (int i = 0; i < 4; ++i) { if (i < 3) s.p0[i] = in.p[i]; s.q0[i] = in.q[i]; }
        r |= GT_BEGIN;
    }
    else if (in.down) {
        s.chord = s.chord || in.any_click; s.other = s.other || in.other_down; s.grabbed = s.grabbed || in.used;
        if (in.pose_ok && !s.have_pose) { s.have_pose = true; for (int i = 0; i < 4; ++i) { if (i < 3) s.p0[i] = in.p[i]; s.q0[i] = in.q[i]; } }
        else if (in.pose_ok) {
            const float dx = in.p[0] - s.p0[0], dy = in.p[1] - s.p0[1], dz = in.p[2] - s.p0[2];
            const float d = std::sqrt(dx * dx + dy * dy + dz * dz), a = quat_angle_deg(s.q0, in.q);
            if (d > s.max_d) s.max_d = d;
            if (a > s.max_deg) s.max_deg = a;
        }
    }
    else if (s.down) {
        s.down = false; r |= GT_END;
        const uint32_t el = now - s.t0;
        int v;
        if (!s.defer) v = GV_PASSED;
        else if (s.chord) v = GV_CHORD;
        else if (s.grabbed || in.used) v = GV_GRAB;
        else if (s.other) v = GV_TWO;
        else if (el >= c.tap_ms) v = GV_HELD;
        else {
            float lim_m, lim_deg; grip_limits(c, el, &lim_m, &lim_deg);
            if (s.max_d >= lim_m) v = GV_MOVED;
            else if (s.max_deg >= lim_deg) v = GV_TURNED;
            else v = GV_SENT;
        }
        if (v == GV_SENT) { r |= GT_FIRE; if (s.grab0) r |= GT_RESTORE; s.fired++; }
        s.last = v; s.last_ms = el; s.last_d = s.max_d; s.last_deg = s.max_deg;
    }
    const bool pass = s.down ? !s.defer : !grip_defers(c.mode, in.battle, in.grab_view, in.cinema);
    if (pass) r |= GT_PASS;
    return r;
}
/// The controllers went away (no sync, the VR pad off): a squeeze in progress ends without a verdict of its own.
inline void grip_reset(GripTap& s) { if (s.down) { s.down = false; s.last = GV_LOST; } }

/// The press slot in the game's poll (input thread), hv_tap_hook's rule (ffxvr_hands.cpp) with the minimum of new packets as
/// a parameter. The game's pad poll (0x62DBA0) ignores a state whose packet did not change, so a press is ORed in until
/// press_ms has passed AND the game got min_polls new packets with it, never at or past k_press_cap_ms; after a release one
/// new packet without the button reaches the game before the next press. polls: the caller's count for this press (it adds
/// 1 on HV_HOOK_COUNT's value 4). Returns 1 hold, 2 release, | 4 count (the HV_HOOK_* values).
/// A quick squeeze uses min_polls = 2, press_ms = grip_tap_press_ms (default 0): the battle CTB scroll (0x89F021) steps a
/// row when R1 is held and the list is at rest (target == shown), and the shown offset slides 11 px (half a row) a tick, so
/// R1 seen on 1 or 2 consecutive UI ticks is exactly one row, 3 or 4 ticks two rows. 2 polls is one row when the game polls
/// once or twice per battle UI tick (the poll and the UI are the same logic frame: about 24 polls a second in the owner's
/// 4 Nov log, 30 Hz logic); two rows only if the UI ticked twice per poll. The tap's 3 polls / 100 ms is 3-4 ticks: 2 rows.
constexpr int32_t k_press_cap_ms = 400;
struct PressHook { uint32_t pkt = 0; bool need_clear = false; };
inline int press_hook(PressHook& h, bool pressed, uint32_t pkt, int32_t el_ms, int32_t press_ms, int32_t polls, int32_t min_polls) {
    const bool new_pkt = pkt != h.pkt; h.pkt = pkt;
    if (!pressed) { if (new_pkt) h.need_clear = false; return 0; }
    if (el_ms < 0 || el_ms >= k_press_cap_ms) { h.need_clear = !new_pkt; return 2; }
    if (h.need_clear) { if (new_pkt) h.need_clear = false; return 0; }
    const int count = new_pkt ? 4 : 0;
    if (el_ms >= press_ms && polls >= min_polls) { h.need_clear = !new_pkt; return 2; }
    return 1 | count;
}
constexpr int k_sh_min_polls = 2;
/// grip_tap_press_ms: 0..150. Longer trips the game's repeat (0x630D30 / 0x6313A0: true on the edge and again once the hold
/// passes 0.2333 s, the double at 0xB41380), so one squeeze in the switch list would step two entries; the hold is about
/// max(press_ms, 2 polls) + one poll, at most about 183 ms at 150.
constexpr int32_t k_press_ms_max = 150;
inline int32_t clamp_press_ms(int ms) { return ms < 0 ? 0 : ms > k_press_ms_max ? k_press_ms_max : ms; }

/// Quick squeezes waiting for the input thread's press slot (render thread only): at most 3 per hand, oldest first,
/// alternating fairly when both hands queued.
struct ShQueue {
    uint8_t n[2] = { 0, 0 }; int next = 0;
    void push(int h) { if (h >= 0 && h < 2 && n[h] < 3) n[h]++; }
    /// The shoulder bit to press now (0: nothing queued).
    uint16_t pop() {
        for (int k = 0; k < 2; ++k) {
            const int h = (next + k) & 1;
            if (n[h]) { n[h]--; next = h ^ 1; return h == 0 ? LSHOULDER : RSHOULDER; }
        }
        return 0;
    }
    void clear() { n[0] = n[1] = 0; }
};

// -- the 3D cinema screen's grab (cinema-grab) ---------------------------------------------------------------------------
/// While the 3D cinema screen is up (the stereo screen shown, its grab on, not blitzball: the caller's `up`), a grip squeezed
/// then is the screen's until it is let go:
///   - one hand: that hand's stick up / down moves the screen farther / nearer, rate m/s at full deflection (linear past the
///     dead zone), within d_min..d_max;
///   - both hands (both poses tracked, at least min_span apart when the second grip closes): the width follows the distance
///     between the hands, as its ratio to that distance at the start, within w_min..w_max; the sticks do nothing meanwhile.
/// Letting go of either grip ends a resize (the other hand goes on as a one-hand grab); letting go of the last ends the grab;
/// the screen going away (`up` false) ends everything. Each end reports CG_COMMIT when a value changed (the caller saves).
/// A grip already held when the screen comes up is not taken (it stays whatever it was). A squeeze that moved or resized the
/// screen is `used` (until the next squeeze of that grip: the quick-squeeze verdict at the release reads it, no LB / RB), and
/// that hand's stick click is masked (`click_hold`: a pushed stick that clicks fires no view chord or reset) until both the
/// grip and the click are let go. A stick the grab took is held back from the game (`stick_hold`) until it is centred.
struct CinemaGrabCfg {
    float w_min = 1.f, w_max = 16.f, d_min = 1.f, d_max = 12.f;   // the screen_width and screen_distance ranges (m)
    float rate = 1.f, dz = 0.2f;                                   // m/s at full deflection; the stick's dead zone
    float centre = 0.25f, min_span = 0.05f;                        // a stick counts as centred under this on both axes; the least hand span (m)
};
struct CinemaGrabIn {
    bool up = false;                                       // the gestures may run now
    bool grip[2] = { false, false };                       // the grips squeezed, after every earlier owner took theirs (0 left, 1 right)
    bool pose_ok[2] = { false, false }; float p[2][3] = { { 0.f, 0.f, 0.f }, { 0.f, 0.f, 0.f } };   // the grip positions (m), any one space
    float stick[2][2] = { { 0.f, 0.f }, { 0.f, 0.f } };    // x, y (-1..1, up +)
    bool click[2] = { false, false };                      // the stick clicks
};
enum { CG_BEGIN_L = 1, CG_BEGIN_R = 2, CG_RESIZE = 4, CG_COMMIT = 8 };
inline float cg_clamp(float v, float lo, float hi) { return v < lo ? lo : (v > hi ? hi : v); }
struct CinemaGrab {
    bool primed = false;                                   // prev holds a real sample (the first step makes no press edge)
    bool prev[2] = { false, false };                       // the grips at the last step
    bool hold[2] = { false, false };                       // this grip is the screen's
    bool used[2] = { false, false };                       // this squeeze moved or resized the screen (kept after the release, until the next squeeze)
    bool stick_hold[2] = { false, false };                 // this stick is held back from the game and the view turn
    bool click_hold[2] = { false, false };                 // this stick's click is masked from everything
    bool resize = false; float d0 = 0.f, w0 = 0.f;        // a two-hand resize: the span and the width at its start
    bool changed = false;                                  // a value changed since the last commit
    bool active() const { return hold[0] || hold[1]; }
    /// One step (dt: seconds since the last, clamped 0..0.1). width / dist: the screen's, changed in place. Returns CG_* bits:
    /// BEGIN_L / BEGIN_R a grab began on that hand (the caller buzzes it), RESIZE a resize began, COMMIT save the values.
    int step(const CinemaGrabCfg& c, const CinemaGrabIn& in, float dt, float* width, float* dist) {
        int ev = 0;
        if (!(dt >= 0.f)) dt = 0.f;
        if (dt > 0.1f) dt = 0.1f;
        if (!primed) { primed = true; prev[0] = in.grip[0]; prev[1] = in.grip[1]; }
        const bool was = active();
        for (int h = 0; h < 2; ++h) {
            const bool g = in.grip[h];
            if (g && !prev[h]) { used[h] = false; if (in.up) { hold[h] = true; ev |= h ? CG_BEGIN_R : CG_BEGIN_L; } }
            if (!g || !in.up) hold[h] = false;
            prev[h] = g;
        }
        if (resize && !(hold[0] && hold[1])) { resize = false; if (changed) { ev |= CG_COMMIT; changed = false; } }   // either grip let go: the size is saved
        if (hold[0] && hold[1]) {
            const bool both = in.pose_ok[0] && in.pose_ok[1];
            float span = 0.f;
            if (both) { const float ex = in.p[1][0] - in.p[0][0], ey = in.p[1][1] - in.p[0][1], ez = in.p[1][2] - in.p[0][2]; span = std::sqrt(ex * ex + ey * ey + ez * ez); }
            if (!resize && both && span >= c.min_span) { resize = true; d0 = span; w0 = *width; ev |= CG_RESIZE; }
            if (resize && both) {   // (a pose lost mid-resize: the width waits)
                const float w = cg_clamp(w0 * span / d0, c.w_min, c.w_max);
                if (w != *width) { *width = w; changed = true; }
                used[0] = used[1] = true;
            }
        }
        else {
            for (int h = 0; h < 2; ++h) {
                if (!hold[h]) continue;
                const float y = in.stick[h][1], a = y < 0.f ? -y : y;
                if (!(a > c.dz)) continue;
                const float k = ((a > 1.f ? 1.f : a) - c.dz) / (1.f - c.dz);   // 0 at the dead zone's edge, 1 at full deflection
                const float d = cg_clamp(*dist + (y > 0.f ? 1.f : -1.f) * c.rate * k * dt, c.d_min, c.d_max);
                if (d != *dist) { *dist = d; changed = true; }
                used[h] = true;
            }
        }
        for (int h = 0; h < 2; ++h) {
            const float x = in.stick[h][0], y = in.stick[h][1];
            const bool off = x > c.centre || x < -c.centre || y > c.centre || y < -c.centre;
            if (hold[h]) stick_hold[h] = true;
            else if (!off) stick_hold[h] = false;
            if (hold[h] && used[h]) click_hold[h] = true;
            else if (!hold[h] && !in.click[h]) click_hold[h] = false;
        }
        if (was && !active() && changed) { ev |= CG_COMMIT; changed = false; }
        return ev;
    }
};

}  // namespace pad
