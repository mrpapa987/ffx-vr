#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""The weapon hands' glue (ffxvr_native.cpp: ffxvr_wpnh_set, the four places that read the sword's line, carry_apply), compiled and
run on Linux. ffxvr_native.cpp itself needs Windows and D3D, so this script cuts those pieces out of it by their first
lines, puts them behind a few stand-ins (the controller state, the clock, diag) and the real pure headers, and builds the
result with g++. It checks what the od-sword2 rule promises at the glue's level: the matrix carry gets is the tuned grip's,
the same in an overdrive's hold as before and after it; the hits get the drawn sword's line only inside the hold; one
"overdrive hold" line is written. It runs Auron's Bushido, Tidus's Swordplay and a Bushido with weapon_hands_od_sword 0.
Run by tests/odsword/run.sh. Usage: glue_check.py <repo root> <out dir>"""
import os
import subprocess
import sys

root, out_dir = sys.argv[1], sys.argv[2]
lines = open(os.path.join(root, 'src', 'native', 'ffxvr_native.cpp'), encoding='utf-8').read().split('\n')


def find(sub, start=0):
    for i in range(start, len(lines)):
        if sub in lines[i]:
            return i
    sys.exit('glue_check: this line is no longer in ffxvr_native.cpp: ' + sub)


g0, g1 = find('bool     g_wpnh_real_blade = false;'), find('static float wpnh_tip_live(int chr)')
w0, w1 = find('constexpr int k_wpnh_slot[2]'), find('/// The calibration (ABI 27)')
t1 = find('ti.hand[1].sword_tip = wpnh_tip_live(2);')
ga = find('char sword_desc[240] = "";')
gb = find('{ const float fw[3] = { 0.f, 0.f, -1.f };', ga)
va = find('in.real_blade = wpnh_blade_live();   // weapon-hands (stage 2b): Tidus')
ba = find('in.hand[1].sword_tip = wpnh_tip_live(2); in.real_blade[1] = wpnh_blade_live();')
ca, cb = find('static int carry_apply(carry::Slot& t, EyeImage* e) {'), find('/// ffxvr_on_draw, only while a slot is live')
ei = find('struct EyeImage { ID3D11Buffer* cb;')
na, nb = find('static void carry_census_note(int idx) {'), find('extern "C" __declspec(dllexport) int ffxvr_on_draw(int which) {')

head = r'''
#include <cmath>
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <initializer_list>
#include "ffxvr_carry.h"
#include "ffxvr_wpnh.h"
#include "ffxvr_odsword.h"
#include "ffxvr_odtarget.h"
#define __declspec(x)
typedef unsigned int UINT;
struct LARGE_INTEGER { long long QuadPart; };
static long long g_clock = 0;
static void QueryPerformanceCounter(LARGE_INTEGER* q) { q->QuadPart = g_clock; }
static LARGE_INTEGER g_qpf = { 9000 };   // the stand-in clock: 100 ticks a frame at 90 frames a second
static char g_last_diag[2048], g_mid_diag[2048]; static int g_diags = 0, g_mids = 0;
static void diag(const char* f, ...) {
    va_list ap; va_start(ap, f); vsnprintf(g_last_diag, sizeof(g_last_diag), f, ap); va_end(ap); g_diags++; printf("      %s\n", g_last_diag);
    if (strstr(g_last_diag, "frames into the window")) { g_mids++; memcpy(g_mid_diag, g_last_diag, sizeof(g_mid_diag)); }
}
static uint32_t g_bh_hidden_last = 12;
struct XrHand { bool grip_valid, grip_tracked, aim_valid; float grip_q[4], grip_p[3], aim_q[4], aim_p[3]; };
static struct { bool ready; XrHand hand[2]; long long time; } g_vrpad;
static uint32_t g_frames;
static struct { bool ok; int tidus, auron; } g_od;
static odg::Driver g_odg; static odt::Runner g_odt;
static carry::Slots g_carry;
// carry_apply's surroundings (D3D and the VR hands stood in for)
#include <vector>
#include <mutex>
static int g_ib_releases = 0;
struct ID3D11Buffer { int unused; void Release() { g_ib_releases++; } }; struct ID3D11Texture2D { int unused; };
enum DXGI_FORMAT { DXGI_FORMAT_UNKNOWN = 0 };
struct FrameEv { char text[400]; }; static std::vector<FrameEv> g_frame_ev; static bool g_frame_live = false; static std::mutex g_mutex;
static ID3D11Buffer g_ib_obj; static unsigned g_draw_n = 372, g_draw_start = 0;
static bool g_in_eye2 = false;
struct InEye2 { bool prev; InEye2() : prev(g_in_eye2) { g_in_eye2 = true; } ~InEye2() { g_in_eye2 = prev; } };
static int g_cb_uploads = 0;
static struct Ctx { void UpdateSubresource(ID3D11Buffer*, UINT, const void*, const void*, UINT, UINT) { g_cb_uploads++; }
                    void IAGetIndexBuffer(ID3D11Buffer** b, DXGI_FORMAT* f, UINT* o) { *b = &g_ib_obj; *f = DXGI_FORMAT_UNKNOWN; *o = 48; } } g_ctx_obj, *g_ctx = &g_ctx_obj;
static UINT palette_start(const uint8_t*, UINT) { return 0; }
static int palette_slots(const uint8_t*, UINT, UINT) { return 0; }
static bool carry_palm_now(int, float*, float*, float*) { return false; }
static float g_grip_R[9] = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }, g_grip_o[3];
static bool carry_grip_now(int, float* R9, float* o3, float* s) { memcpy(R9, g_grip_R, sizeof(g_grip_R)); memcpy(o3, g_grip_o, sizeof(g_grip_o)); *s = 11.4f; return true; }
static bool g_carry_log_move = false; extern uint32_t g_wpnh_small;   // (defined in the cut-out weapon hands part)
static ID3D11Texture2D g_tex_obj, *g_cur_rtv0_tex = &g_tex_obj, *g_scene_tex = &g_tex_obj, *g_scene_live_tex = nullptr;
static ID3D11Texture2D* ps_tex(UINT) { return &g_tex_obj; }
static float g_hb_eye[3], g_hb_Rn[9]; static uint32_t g_hb_cam_frame = 0xFFFFFFFFu;
// the automatic frame census (ffxvr_native.cpp frame_arm_auto), stood in for: what was asked, and at which push
static int g_census_n = 0, g_census_refuse = 0; static char g_census_why[8][128]; static uint32_t g_census_frame[8];
static int g_pics = 0;   // the window's pictures (ffxvr_native.cpp measure_auto), stood in for: how many were asked for
static bool measure_auto(const wchar_t*, int, unsigned) { g_pics++; return true; }
static bool frame_arm_auto(const char* reason, int prio = 2) {
    (void)prio;
    if (g_census_refuse) return false;
    if (g_census_n < 8) { snprintf(g_census_why[g_census_n], sizeof(g_census_why[0]), "%s", reason); g_census_frame[g_census_n] = g_frames; }
    g_census_n++; return true;
}
'''
tail = r'''
static int g_fail = 0;
static void check(bool ok, const char* what) { if (!ok) g_fail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
static const float k_auron[7] = { 3.5f, 0.1f, 0.f, 68.f, -20.f, -122.f, 120.f }, k_tidus[7] = { 1.4f, -0.1f, 0.f, 71.f, -18.f, -139.f, 100.f };
struct Run { int chr, battle; const float* grip; bool sword, census; };
static Run g_run; static bool g_same; static int g_live, g_live_out; static uint32_t g_fill_frame;
static int frame(int motion, int cflags, int od, bool in_hold) {
    wpnh::Push p; memset(&p, 0, sizeof(p));
    p.bytes = static_cast<int32_t>(sizeof(p)); p.flags = wpnh::F_ON | wpnh::F_OD | wpnh::F_LOG | (g_run.sword ? wpnh::F_SWORD : 0);
    p.battle = g_run.battle; p.chr = g_run.chr; p.motion = motion; p.idle = 0x10;
    p.cflags = wpnh::C_RIDES | cflags; p.root[0] = 12.f; p.root[2] = -30.f;
    for (int h = 0; h < 2; ++h) {
        wpnh::Hand& x = p.h[h]; x.slot = 16 + h; x.model = 0x1000u + static_cast<uint32_t>(h); x.model_id = (g_run.chr == 0 ? 0x4006 : 0x4016) + 0x40 * h; x.alpha = 1.f; x.attached = 1;
        x.nkeys = 3; x.kslot = x.slot; x.kmodel = x.model; x.kmodel_id = x.model_id; x.kbattle = g_run.battle;
        if (h == 0) memcpy(x.grip, g_run.grip, sizeof(x.grip));
    }
    uint32_t keys[2 * wpnh::k_keys * 3]; for (uint32_t& k : keys) k = 7u;
    g_od.ok = true; g_od.auron = g_run.chr == 2 ? od : 0; g_od.tidus = g_run.chr == 0 ? od : 0;
    const int bits = ffxvr_wpnh_set(&p, keys, nullptr);
    const carry::Slot& t = g_carry.s[0];
    float m[12]; wpnh::grip_matrix(g_run.grip, m);
    if (t.act && memcmp(t.m, m, sizeof(m)) != 0) g_same = false;   // the matrix carry draws the weapon with: the tuned grip's, bit for bit
    if (wpnh_tip_live(g_run.chr) > 0.f) { if (in_hold) g_live++; else g_live_out++; }
    if (t.act) g_carry.s[0].st.n[carry::V_MOVE] = 3;   // the frame's draws: carry moved the sword's segments
    if (t.act && g_wpnh_draw.want) {   // ... and, asked, one of them as it went out (carry_apply's part, stood in for: the eye 50.7 units up, the grip 0.45 m from it)
        WpnhDraw& wd = g_wpnh_draw; wd.want = false; wd.have = true; wd.frame = g_frames; g_fill_frame = g_frames; wd.got1 = wd.got2 = 0x1F; wd.sc = 11.4f; wd.scene_rt = true;
        const float eye[3] = { 26.1f, 50.7f, -11.5f }, grip[3] = { 26.1f, 48.7f, -6.77f }, game[3] = { 22.84f, 48.25f, -9.95f }, clip[4] = { 0.5f, -1.f, 4.9f, 5.f };
        memcpy(wd.seen.eye, eye, sizeof(eye)); memcpy(wd.grip, grip, sizeof(grip)); memcpy(wd.target, grip, sizeof(grip)); memcpy(wd.seen.moved, grip, sizeof(grip));
        memcpy(wd.game, game, sizeof(game)); memcpy(wd.seen.clip, clip, sizeof(clip)); wd.seen.pvw = true;
    }
    g_frames++; g_clock += 100;
    return bits;
}
/// One battle: idle with the weapon in the hand, the overdrive (its skill motion, the wait, the window), its end, idle again.
static void run(const Run& r, const char* name) {
    g_run = r; g_same = true; g_live = g_live_out = 0; g_mids = 0; g_mid_diag[0] = 0; g_fill_frame = 0;
    const int c0 = g_census_n;
    const int stance = r.chr == 2 ? 0xB0 : 0x79;
    char w[200]; printf("-- %s\n", name);
    for (int i = 0; i < 120; ++i) frame(0x10, 0, 0, false);
    const bool before = g_carry.s[0].act && g_carry.s[0].blend >= 1.f && g_live_out == 0 && !wpnh_blade_live();
    int bits = 0;
    for (int i = 0; i < 40; ++i) bits = frame(0x78, wpnh::C_ODCMD, 0, true);
    for (int i = 0; i < 100; ++i) bits = frame(stance, wpnh::C_ODCMD, 0, true);
    for (int i = 0; i < 300; ++i) bits = frame(stance, wpnh::C_ODCMD, 4, true);
    const float len = r.grip[6] * 0.01f;
    const bool held = (bits & 4) != 0 && g_carry.s[0].blend >= 1.f && wpnh_blade_live();
    const ods::Line want = ods::line_of(r.grip, r.chr);
    const bool line_ok = r.sword ? g_wpnh_line.ok && odg::len(g_wpnh_line.o - want.o) < 1e-7f && odg::len(g_wpnh_line.d - want.d) < 1e-7f && fabsf(wpnh_tip_live(r.chr) - len) < 1e-6f
                                 : !g_wpnh_line.ok && wpnh_tip_live(r.chr) == 0.f;
    const int d0 = g_diags;
    frame(r.chr == 2 ? 0xB1 : 0x79, wpnh::C_ODCMD, 0, false);   // the word back to 0: the window ended
    snprintf(w, sizeof(w), "overdrive hold (%s, weapon model 0x%04X, actor #16): latched 440 frames", r.chr == 0 ? "Tidus" : "Auron", r.chr == 0 ? 0x4006 : 0x4016);
    bool one_line = g_diags == d0 + 1 && strstr(g_last_diag, w) && strstr(g_last_diag, "the sword drawn in the hand in 440 of them,") && strstr(g_last_diag, "a window opened: yes")
                 && strstr(g_last_diag, "ended: the overdrive window ended");
    if (r.sword) one_line = one_line && strstr(g_last_diag, "hits measured on the sword in 440 frames") && strstr(g_last_diag, r.chr == 0 ? "51 deg off its -Z" : "37 deg off its -Z")
                         && strstr(g_last_diag, r.chr == 0 ? ", 9 deg off the pointing ray" : ", 23 deg off the pointing ray");
    else one_line = one_line && strstr(g_last_diag, "hits measured on the sword in 0 frames: the setting is off");
    for (int i = 0; i < 60; ++i) frame(r.chr == 2 ? 0xB1 : 0x10, 0, 0, false);
    check(before, "before the overdrive: the sword in the hand at weight 1, the right blade not hidden, no sword line for the hits");
    check(held, "in the hold: latched, weight 1, the right glowing blade hidden");
    check(line_ok, r.sword ? "the hits' line is ods::line_of of the grip the draw got, the tip the grip's blade length up it" : "the setting off: no sword line and no tip for the hits (the hand / the settings' blade)");
    check(g_same, "the matrix carry draws the sword with is the tuned grip's on every frame: before, in and after the hold (nothing turns it)");
    check(r.sword ? g_live == 440 && g_live_out == 0 : g_live == 0 && g_live_out == 0, r.sword ? "the sword's line is live for the hits only inside the hold" : "the setting off: the sword's line is never live");
    check(one_line, "one \"overdrive hold\" line at its end: the sword's model id, the frames latched and drawn, the line, the reason");
    check(g_wpnh_tip == 0.f && !wpnh_blade_live(), "after the hold: the hits are the hand's / the settings' blade again");
    check(g_mids == 1 && strstr(g_mid_diag, "46 frames into the window") && strstr(g_mid_diag, "the draw's eye (-26.10 -50.70 -11.50)") && strstr(g_mid_diag, "0.45 m from that eye")
          && strstr(g_mid_diag, "the weapon's game root (-22.84 -48.25 -9.95)") && strstr(g_mid_diag, "0.00 units from its target, on screen at (0.10 -0.20) of -1..1, 0.44 m deep")
          && strstr(g_mid_diag, "eye 1 0x1F / eye 2 0x1F") && strstr(g_mid_diag, "into the scene target") && strstr(g_mid_diag, "the draw's camera is the published one") && strstr(g_mid_diag, "12 draws hidden"),
          "one mid-window line, half a second in: the draw's eye, the grip and its distance, the game root, the moved draw on screen, the blocks, the target, the camera");
    // the hold's two frame censuses (the first two holds of a character a session): asked at the hold's first push and one push before
    // the draw the mid-window line measures (a census is live from the Present after its arm: the same frame)
    char who[80]; snprintf(who, sizeof(who), "weapon hands: %s's overdrive hold, battle %d", r.chr == 0 ? "Tidus" : "Auron", r.battle);
    if (r.census)
        check(g_census_n == c0 + 2 && strstr(g_census_why[c0], who) && strstr(g_census_why[c0], "its first frame (before the window)") && strstr(g_census_why[c0 + 1], who)
              && strstr(g_census_why[c0 + 1], "in the window") && g_census_frame[c0 + 1] + 1u == g_fill_frame && strlen(g_census_why[c0 + 1]) < 112,
              "two frame censuses asked for: the hold's first frame, and the frame the mid-window line measures");
    else check(g_census_n == c0 && g_mids == 1, "a third hold of the same character this session: no frame census (the mid-window line is still written)");
}
// -- carry_apply itself: the camera measurement in place (it changes nothing about the draw) -------------------------------------
static const float k_Rn[9] = { -0.857f, 0.f, 0.515f,   0.f, 1.f, 0.f,   -0.515f, 0.f, -0.857f };   // a view rotation (rows right, up, back), unit to 3 digits
static void image_of(std::vector<uint8_t>& img, const float* eye, const float* W) {
    img.assign(1872, 0); const UINT base = 64, wb = base + carry::k_world_off;
    float Rn[9]; memcpy(Rn, k_Rn, sizeof(Rn));
    { const float n0 = sqrtf(Rn[0] * Rn[0] + Rn[2] * Rn[2]); Rn[0] /= n0; Rn[2] /= n0; Rn[6] = -Rn[2]; Rn[8] = Rn[0]; }
    float V[16], I[16], Pj[16] = { 0.9f, 0, 0, 0,   0, 0.84f, 0, 0,   0, 0, -1.f, -1.f,   0, 0, -1.f, 0 }, Wi[16], t[16], PV[16];
    carry::m4_identity(V); carry::m4_identity(I);
    for (int r = 0; r < 3; ++r) { for (int c = 0; c < 3; ++c) { V[r*4+c] = Rn[r*3+c]; I[r*4+c] = Rn[c*3+r]; } V[r*4+3] = -(Rn[r*3]*eye[0] + Rn[r*3+1]*eye[1] + Rn[r*3+2]*eye[2]); I[r*4+3] = eye[r]; }
    memcpy(&img[base], V, 64); memcpy(&img[base + 64], Pj, 64); memcpy(&img[base + 256], I, 64); memcpy(&img[wb], W, 64);
    carry::m4_mul(V, W, t); memcpy(&img[wb + 64], t, 64); carry::m4_inverse(W, Wi); memcpy(&img[wb + 128], Wi, 64);
    carry::m4_mul(Pj, V, PV); carry::m4_mul(PV, W, t); memcpy(&img[wb + 192], t, 64); carry::m4_mul(Wi, I, t); memcpy(&img[wb + 256], t, 64);
    memcpy(g_hb_Rn, Rn, sizeof(Rn));   // (the published rotation: this view's)
}
static void carry_apply_checks() {
    printf("-- carry_apply (the draw's own camera: measured, never acted on)\n");
    const float eye[3] = { 26.1f, 50.7f, -11.5f }; float W[16]; carry::m4_identity(W); W[3] = 22.84f; W[7] = 48.25f; W[11] = -9.95f;
    g_grip_o[0] = 24.f; g_grip_o[1] = 48.7f; g_grip_o[2] = -7.f;
    ID3D11Buffer cb; carry::Slot& t = g_carry.s[0];
    t = carry::Slot(); t.flags = carry::F_ON | carry::F_GRIP | carry::F_NEAR; t.act_hand = 1; t.blend = 1.f; wpnh::grip_matrix(k_auron, t.m);
    auto fresh = [&](EyeImage& e) { image_of(e.eye1, eye, W); e.eye2 = e.eye1; e.cb = &cb; e.size = 1872; e.base = 64; e.frame = g_frames; e.kind = 1; e.has_world = true; e.world_small = false;
                                    e.world_pos[0] = W[3]; e.world_pos[1] = W[7]; e.world_pos[2] = W[11]; e.carry_slot = 0; e.carry_v = 0; };
    // the move the chain gives for the grip as it is now, with no camera in it at all: what every image must be, byte for byte
    auto chain = [&](std::vector<uint8_t>& ref) { float TR[9], To[3], BR[9], Bo[3], D[16]; bool tr = false; carry::hand_target(g_grip_R, g_grip_o, 11.4f, t.m, TR, To);
                                                  carry::blend_target(W, TR, To, 1.f, BR, Bo); carry::anchor(BR, Bo, W, D, &tr); carry::move_image(ref.data(), 1872, 64, 0, 0, D); };
    // 1. the published camera is the draw's own
    EyeImage e; fresh(e); memcpy(g_hb_eye, eye, sizeof(eye)); g_hb_cam_frame = g_frames; g_wpnh_cam_diff = 0; g_wpnh_draw = WpnhDraw(); g_wpnh_draw.want = true;
    std::vector<uint8_t> ref = e.eye1; chain(ref);
    const int v1 = carry_apply(t, &e);
    check(v1 == carry::V_MOVE && e.eye1 == ref && e.eye2 == ref && g_wpnh_cam_diff == 0 && g_cb_uploads == 1, "the draw's camera is the published one: the image is the chain's move (every byte), nothing counted");
    const float de = sqrtf((g_wpnh_draw.grip[0] - eye[0]) * (g_wpnh_draw.grip[0] - eye[0]) + (g_wpnh_draw.grip[1] - eye[1]) * (g_wpnh_draw.grip[1] - eye[1]) + (g_wpnh_draw.grip[2] - eye[2]) * (g_wpnh_draw.grip[2] - eye[2]));
    check(g_wpnh_draw.have && !g_wpnh_draw.want && !g_wpnh_draw.cam_diff && g_wpnh_draw.seen.pvw && g_wpnh_draw.got1 == 0x1F && g_wpnh_draw.scene_rt && fabsf(g_wpnh_draw.seen.eye[1] - 50.7f) < 1e-4f && de > 3.f && de < 8.f
          && fabsf(g_wpnh_draw.game[1] - 48.25f) < 1e-4f, "asked, the draw as it went out is captured for the log line (its eye, the grip, the game root, the blocks)");
    // 2. the published camera 30.4 units higher than the draw's, and the grip with it: counted and reported, and the image is still
    //    exactly the chain's move for that grip (round 3 moved the target here; the review took that out)
    EyeImage f; fresh(f); const float pub[3] = { eye[0], eye[1] + 30.4f, eye[2] }; memcpy(g_hb_eye, pub, sizeof(pub)); g_grip_o[1] += 30.4f; g_wpnh_draw = WpnhDraw(); g_wpnh_draw.want = true;
    std::vector<uint8_t> ref2 = f.eye1; chain(ref2);
    const int v2 = carry_apply(t, &f);
    check(v2 == carry::V_MOVE && f.eye1 == ref2 && f.eye2 == ref2 && ref2 != ref && g_wpnh_cam_diff == 1 && g_wpnh_draw.cam_diff && fabsf(g_wpnh_draw.cam_off - 30.4f) < 1e-3f && fabsf(g_wpnh_draw.target[1] - (48.7f + 30.4f)) < 0.5f,
          "a published camera 30.4 units above the draw's: counted and reported (30.4 units), and the image is the chain's move all the same (the measurement moves nothing)");
    // 3. no camera published this frame: nothing measured, the same image
    g_hb_cam_frame = g_frames - 1u; EyeImage h; fresh(h); g_wpnh_cam_diff = 0; g_wpnh_draw = WpnhDraw(); g_wpnh_draw.want = true;
    carry_apply(t, &h);
    check(g_wpnh_cam_diff == 0 && h.eye1 == ref2 && !g_wpnh_draw.cam_diff && g_wpnh_draw.cam_off == 0.f, "no camera published this frame: nothing measured, the same image");
    // the census note of a moved draw (a census frame only): the slot, the game's place and the moved one, the texture, the index buffer
    g_eye2_cur = &f; f.carry_slot = 1; g_frame_ev.clear(); g_frame_live = false; carry_census_note(131);
    const bool quiet = g_frame_ev.empty();
    g_frame_live = true; g_ib_releases = 0; carry_census_note(131); g_frame_live = false;
    carry::Seen sf; carry::seen(f.eye1.data(), 1872, 64, &sf);
    char want[160]; snprintf(want, sizeof(want), "world (22.84 48.25 -9.95) -> (%.2f %.2f %.2f)", static_cast<double>(sf.moved[0]), static_cast<double>(sf.moved[1]), static_cast<double>(sf.moved[2]));
    if (!g_frame_ev.empty()) printf("%s\n", g_frame_ev[0].text);
    check(quiet && g_frame_ev.size() == 1 && strstr(g_frame_ev[0].text, "carry: frame draw 131 MOVED to the VR hand (slot 0)") && strstr(g_frame_ev[0].text, want)
          && strstr(g_frame_ev[0].text, "+48, DrawIndexed 372 from 0") && g_ib_releases == 1 && strlen(g_frame_ev[0].text) < 300,
          "a census frame: one note for a moved draw (the slot, the game's place and the moved one, the texture, the index buffer); no census: nothing");
    f.carry_slot = 0; g_frame_live = true; carry_census_note(132); g_frame_live = false;
    check(g_frame_ev.size() == 1, "a draw no slot took: no note");
    g_eye2_cur = nullptr; g_frame_ev.clear();
    t = carry::Slot(); g_wpnh_draw = WpnhDraw(); g_cb_uploads = 0;
}
int main() {
    carry_apply_checks();
    g_odg.cfg.on = true; g_odg.cfg.auron = true; g_odg.cfg.auron_mode = 2; g_odg.cfg.tidus = true;
    g_vrpad.ready = true; g_vrpad.hand[1].grip_valid = true; g_vrpad.hand[1].aim_valid = true;
    // the stand-in controller: the grip's rotation the identity, the pointing ray 60 degrees from the grip's -Z toward its -Y (a
    // turn of -60 degrees about X): (0, -0.87, -0.5), below the handle's own line as on a real controller
    g_vrpad.hand[1].grip_q[3] = 1.f; g_vrpad.hand[1].aim_q[0] = -0.5f; g_vrpad.hand[1].aim_q[3] = 0.8660254f;
    const Run auron = { 2, 1, k_auron, true, true }, tidus = { 0, 2, k_tidus, true, true }, off = { 2, 3, k_auron, false, true }, third = { 2, 4, k_auron, true, false };
    run(auron, "Auron's Bushido, weapon_hands_od_sword 1");
    run(tidus, "Tidus's Swordplay, weapon_hands_od_sword 1");
    run(off, "Auron's Bushido, weapon_hands_od_sword 0");
    run(third, "Auron's Bushido again (his third hold of the session)");
    printf("glue: %d failed\n", g_fail);
    return g_fail ? 1 : 0;
}
'''
src = head + '\n'.join(lines[g0:g1 + 1]) + '\n' + '\n'.join(lines[w0:w1]) + '\n'
src += 'static void t_odt_tick(const odg::FrameIn& gi) {\n    odt::In ti;\n' + '\n'.join(lines[t1:t1 + 2]) + '\n    (void)gi;\n}\n'
src += 'static void t_odg_tick() {\n    odg::FrameIn in;\n' + '\n'.join(lines[ga:gb]) + '\n}\n'
src += 'static void t_odv_build() {\n    odv::In in;\n' + '\n'.join(lines[va:va + 3]) + '\n}\n'
src += 'static void t_odt_build() {\n    odt::In in;\n' + '\n'.join(lines[ba:ba + 2]) + '\n}\n'
src += lines[ei] + '\nstatic EyeImage* g_eye2_cur = nullptr;\n' + '\n'.join(lines[ca:cb]) + '\n' + '\n'.join(lines[na:nb]) + '\n'
src += 'static void t_all() { t_odt_tick(odg::FrameIn()); t_odg_tick(); t_odv_build(); t_odt_build(); }\n' + tail
cpp, exe = os.path.join(out_dir, 'ffxvr_glue_check.cpp'), os.path.join(out_dir, 'ffxvr_glue_check')
open(cpp, 'w', encoding='utf-8').write(src)
cmd = ['g++', '-std=c++17', '-O1', '-Wall', '-Wextra', '-Wno-unused-function', '-Wno-unused-variable', '-Wno-unused-but-set-variable',
       '-Wno-missing-field-initializers', '-I' + os.path.join(root, 'src', 'native'), cpp, '-o', exe]
r = subprocess.run(cmd)
if r.returncode != 0:
    sys.exit('glue_check: the glue did not compile')
sys.exit(subprocess.run([exe]).returncode)
