// SPDX-License-Identifier: MIT
// cinema_chord_test.cpp -- the 3D cinema chord (ffxvr_pad.h pad::CinemaChord, issues-67): right grip + left stick click
// fires once per left click; never with the reset chord's left grip or Virtual Desktop's both-clicks, even when the second
// click lands a few polls after the first. Pure header: g++ on Linux, no Windows, no game. Run: tests/odsword/run.sh (step 6).
#include <cstdio>
#include <cstdint>

#include "ffxvr_pad.h"

static int g_fail = 0, g_n = 0;
static void check(bool ok, const char* what) { g_n++; if (!ok) g_fail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }

/// One poll every 11 ms (90 Hz). Each sample: right grip, left grip, left click, right click, for `ms`.
struct Run {
    pad::CinemaChord c; uint32_t now = 1000; int fires = 0; bool held_seen = false; uint32_t t_fire = 0;
    void hold(uint32_t ms, bool rg, bool lg, bool lc, bool rc) {
        for (uint32_t t = 0; t < ms; t += 11) {
            now += 11;
            if (c.step(rg, lg, lc, rc, now)) { fires++; t_fire = now; }
            held_seen |= c.held;
        }
    }
};

int main() {
    {   Run r; r.hold(50, true, false, false, false); const uint32_t t0 = r.now; r.hold(200, true, false, true, false); r.hold(50, true, false, false, false);
        check(r.fires == 1 && r.held_seen && r.t_fire - t0 >= pad::k_vd_delay_ms && r.t_fire - t0 < pad::k_vd_delay_ms + 22, "grip, then a 200 ms click: one fire, about 80 ms into the click, the pad held back"); }
    {   Run r; r.hold(50, true, false, false, false); r.hold(44, true, false, true, false); const int before = r.fires; r.hold(22, true, false, false, false);
        check(before == 0 && r.fires == 1, "a quick 44 ms click: fires on its release"); }
    {   Run r; r.hold(50, true, false, false, false); r.hold(22, true, false, true, false); r.hold(300, true, false, true, true); r.hold(100, true, false, true, false); r.hold(30, true, false, false, false);
        check(r.fires == 0, "Virtual Desktop's both-clicks with the right grip held, the right click 22 ms late and let go first: never"); }
    {   Run r; r.hold(50, true, false, false, true); r.hold(200, true, false, true, true); r.hold(30, false, false, false, false);
        check(r.fires == 0, "both-clicks, the right click first: never"); }
    {   Run r; r.hold(300, false, true, true, false); r.hold(200, true, false, true, false); r.hold(30, true, false, false, false);
        check(r.fires == 0, "the reset chord (left grip + left click), then the left grip let go and the right squeezed, the click held: never"); }
    {   Run r; r.hold(50, true, false, false, false); r.hold(33, true, false, true, false); r.hold(200, true, true, true, false); r.hold(30, true, false, false, false);
        check(r.fires == 0, "the left grip squeezed before the 80 ms are up: never"); }
    {   Run r; r.hold(40, false, false, true, false); r.hold(30, false, false, false, false);
        check(r.fires == 0 && !r.held_seen, "the left click alone (Back): never, the pad not held back"); }
    {   Run r; r.hold(50, true, false, false, false); r.hold(400, true, false, true, false); r.hold(30, true, false, false, false);
        r.hold(150, true, false, true, false); r.hold(30, true, false, false, false);
        check(r.fires == 2, "two clicks with the grip held: two fires (one per click, none on the long click's release)"); }
    {   Run r; r.hold(50, true, false, false, false); r.hold(33, true, false, true, false); r.hold(33, false, false, true, false); r.hold(30, false, false, false, false);
        check(r.fires == 0, "the right grip let go before 80 ms, the click let go later: never"); }
    printf("%d checks, %d failed\n", g_n, g_fail);
    return g_fail ? 1 : 0;
}
