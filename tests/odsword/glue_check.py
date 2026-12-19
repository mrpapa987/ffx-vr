#!/usr/bin/env python3
# SPDX-License-Identifier: MIT
"""The weapon hands' glue (ffxvr_native.cpp: ffxvr_wpnh_set and the four places that read the sword's line), compiled and
run on Linux. ffxvr_native.cpp itself needs Windows and D3D, so this script cuts those pieces out of it by their first
lines, puts them behind a few stand-ins (the controller state, the clock, diag) and the real pure headers, and builds the
result with g++. It checks what the od-sword2 rule promises at the glue's level: the matrix carry gets is the tuned grip's,
the same in an overdrive's hold as before and after it; the hits get the drawn sword's line only inside the hold; one
"overdrive hold" line is written. Run by tests/odsword/run.sh. Usage: glue_check.py <repo root> <out dir>"""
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
static const float k_grip[7] = { 3.5f, 0.1f, 0.f, 68.f, -20.f, -122.f, 120.f };
static bool g_same = true; static int g_live = 0, g_live_out = 0;
static int frame(int motion, int cflags, int od, bool in_hold) {
    wpnh::Push p; memset(&p, 0, sizeof(p));
    p.bytes = static_cast<int32_t>(sizeof(p)); p.flags = wpnh::F_ON | wpnh::F_OD | wpnh::F_SWORD | wpnh::F_LOG; p.battle = 1; p.chr = 2; p.motion = motion; p.idle = 0x10;
    p.cflags = wpnh::C_RIDES | cflags; p.root[0] = 12.f; p.root[2] = -30.f;
    for (int h = 0; h < 2; ++h) {
        wpnh::Hand& x = p.h[h]; x.slot = 16 + h; x.model = 0x1000u + static_cast<uint32_t>(h); x.model_id = 0x4016 + h; x.alpha = 1.f; x.attached = 1;
        x.nkeys = 3; x.kslot = x.slot; x.kmodel = x.model; x.kmodel_id = x.model_id; x.kbattle = 1;
        if (h == 0) memcpy(x.grip, k_grip, sizeof(k_grip));
    }
    uint32_t keys[2 * wpnh::k_keys * 3]; for (uint32_t& k : keys) k = 7u;
    g_od.ok = true; g_od.auron = od;
    const int bits = ffxvr_wpnh_set(&p, keys, nullptr);
    const carry::Slot& t = g_carry.s[0];
    float m[12]; wpnh::grip_matrix(k_grip, m);
    if (t.act && memcmp(t.m, m, sizeof(m)) != 0) g_same = false;   // the matrix carry draws the weapon with: the tuned grip's, bit for bit
    const float tip = wpnh_tip_live(2);
    if (tip > 0.f) { if (in_hold) g_live++; else g_live_out++; }
    if (t.act) g_carry.s[0].st.n[carry::V_MOVE] = 3;   // the frame's draws: carry moved the sword's three segments
    g_frames++; g_clock += 100;
    return bits;
}
int main() {
    g_odg.cfg.on = true; g_odg.cfg.auron = true; g_odg.cfg.auron_mode = 2;
    g_vrpad.ready = true; g_vrpad.hand[1].grip_valid = true; g_vrpad.hand[1].aim_valid = true;
    g_vrpad.hand[1].grip_q[3] = 1.f; g_vrpad.hand[1].aim_q[0] = 0.5f; g_vrpad.hand[1].aim_q[3] = 0.8660254f;   // the aim ray 60 degrees below the grip's -Z
    for (int i = 0; i < 120; ++i) frame(0x10, 0, 0, false);
    const bool before = g_carry.s[0].act && g_carry.s[0].blend >= 1.f && g_live_out == 0;
    int bits = 0;
    for (int i = 0; i < 40; ++i) bits = frame(0x78, wpnh::C_ODCMD, 0, true);
    for (int i = 0; i < 100; ++i) bits = frame(0xB0, wpnh::C_ODCMD, 0, true);
    for (int i = 0; i < 300; ++i) bits = frame(0xB0, wpnh::C_ODCMD, 4, true);
    const bool in_hold = (bits & 4) != 0 && g_carry.s[0].blend >= 1.f && g_wpnh_line.ok && fabsf(wpnh_tip_live(2) - 1.2f) < 1e-6f && wpnh_blade_live();
    const ods::Line want = ods::line_of(k_grip, 2);
    const bool line_ok = odg::len(g_wpnh_line.o - want.o) < 1e-7f && odg::len(g_wpnh_line.d - want.d) < 1e-7f;
    const int d0 = g_diags;
    frame(0xB1, wpnh::C_ODCMD, 0, false);   // the word back to 0: the window ended
    const bool one_line = g_diags == d0 + 1 && strstr(g_last_diag, "overdrive hold (Auron): latched 440 frames") && strstr(g_last_diag, "the sword drawn in the hand in 440 of them,")
                       && strstr(g_last_diag, "a window opened: yes") && strstr(g_last_diag, "hits measured on the sword in 4") && strstr(g_last_diag, "37 deg off its -Z")
                       && strstr(g_last_diag, "deg off the pointing ray") && strstr(g_last_diag, "ended: the overdrive window ended");
    for (int i = 0; i < 60; ++i) frame(0xB1, wpnh::C_ODCMD, 0, false);
    check(before, "before the overdrive: the sword in the hand at weight 1, no sword line for the hits");
    check(in_hold, "in the hold: latched, weight 1, the right blade hidden, the hits' tip 120 cm up the blade");
    check(line_ok, "the hits' line is ods::line_of of the grip the draw got");
    check(g_same, "the matrix carry draws the sword with is the tuned grip's on every frame: before, in and after the hold (nothing turns it)");
    check(g_live >= 430 && g_live_out == 0, "the sword's line is live for the hits only inside the hold");
    check(one_line, "one \"overdrive hold\" line at its end, with the frames latched, drawn, the line and the reason");
    check(g_wpnh_tip == 0.f && !wpnh_blade_live(), "after the hold: the hits are the hand's / the settings' blade again");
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
