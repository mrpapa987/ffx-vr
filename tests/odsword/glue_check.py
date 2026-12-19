#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""The weapon hands' glue (ffxvr_native.cpp: ffxvr_wpnh_set and the four places that read the sword's line), compiled and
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
static char g_last_diag[2048]; static int g_diags = 0;
static void diag(const char* f, ...) { va_list ap; va_start(ap, f); vsnprintf(g_last_diag, sizeof(g_last_diag), f, ap); va_end(ap); g_diags++; printf("      %s\n", g_last_diag); }
struct XrHand { bool grip_valid, grip_tracked, aim_valid; float grip_q[4], grip_p[3], aim_q[4], aim_p[3]; };
static struct { bool ready; XrHand hand[2]; long long time; } g_vrpad;
static uint32_t g_frames;
static struct { bool ok; int tidus, auron; } g_od;
static odg::Driver g_odg; static odt::Runner g_odt;
static carry::Slots g_carry;
'''
tail = r'''
static int g_fail = 0;
static void check(bool ok, const char* what) { if (!ok) g_fail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
static const float k_auron[7] = { 3.5f, 0.1f, 0.f, 68.f, -20.f, -122.f, 120.f }, k_tidus[7] = { 1.4f, -0.1f, 0.f, 71.f, -18.f, -139.f, 100.f };
struct Run { int chr, battle; const float* grip; bool sword; };
static Run g_run; static bool g_same; static int g_live, g_live_out;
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
    g_frames++; g_clock += 100;
    return bits;
}
/// One battle: idle with the weapon in the hand, the overdrive (its skill motion, the wait, the window), its end, idle again.
static void run(const Run& r, const char* name) {
    g_run = r; g_same = true; g_live = g_live_out = 0;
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
}
int main() {
    g_odg.cfg.on = true; g_odg.cfg.auron = true; g_odg.cfg.auron_mode = 2; g_odg.cfg.tidus = true;
    g_vrpad.ready = true; g_vrpad.hand[1].grip_valid = true; g_vrpad.hand[1].aim_valid = true;
    // the stand-in controller: the grip's rotation the identity, the pointing ray 60 degrees from the grip's -Z toward its -Y (a
    // turn of -60 degrees about X): (0, -0.87, -0.5), below the handle's own line as on a real controller
    g_vrpad.hand[1].grip_q[3] = 1.f; g_vrpad.hand[1].aim_q[0] = -0.5f; g_vrpad.hand[1].aim_q[3] = 0.8660254f;
    const Run auron = { 2, 1, k_auron, true }, tidus = { 0, 2, k_tidus, true }, off = { 2, 3, k_auron, false };
    run(auron, "Auron's Bushido, weapon_hands_od_sword 1");
    run(tidus, "Tidus's Swordplay, weapon_hands_od_sword 1");
    run(off, "Auron's Bushido, weapon_hands_od_sword 0");
    printf("glue: %d failed\n", g_fail);
    return g_fail ? 1 : 0;
}
'''
src = head + '\n'.join(lines[g0:g1 + 1]) + '\n' + '\n'.join(lines[w0:w1]) + '\n'
src += 'static void t_odt_tick(const odg::FrameIn& gi) {\n    odt::In ti;\n' + '\n'.join(lines[t1:t1 + 2]) + '\n    (void)gi;\n}\n'
src += 'static void t_odg_tick() {\n    odg::FrameIn in;\n' + '\n'.join(lines[ga:gb]) + '\n}\n'
src += 'static void t_odv_build() {\n    odv::In in;\n' + '\n'.join(lines[va:va + 3]) + '\n}\n'
src += 'static void t_odt_build() {\n    odt::In in;\n' + '\n'.join(lines[ba:ba + 2]) + '\n}\n'
src += 'static void t_all() { t_odt_tick(odg::FrameIn()); t_odg_tick(); t_odv_build(); t_odt_build(); }\n' + tail
cpp, exe = os.path.join(out_dir, 'ffxvr_glue_check.cpp'), os.path.join(out_dir, 'ffxvr_glue_check')
open(cpp, 'w', encoding='utf-8').write(src)
cmd = ['g++', '-std=c++17', '-O1', '-Wall', '-Wextra', '-Wno-unused-function', '-Wno-unused-variable', '-Wno-unused-but-set-variable',
       '-Wno-missing-field-initializers', '-I' + os.path.join(root, 'src', 'native'), cpp, '-o', exe]
r = subprocess.run(cmd)
if r.returncode != 0:
    sys.exit('glue_check: the glue did not compile')
sys.exit(subprocess.run([exe]).returncode)
