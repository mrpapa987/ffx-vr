// SPDX-License-Identifier: MIT
// cinema_grab_test.cpp -- the 3D cinema screen's grab (ffxvr_pad.h pad::CinemaGrab, cinema-grab): one hand's stick moves the
// screen farther / nearer, both hands resize it, the ends commit, the masks (stick until centred, click after use), and the
// quick-squeeze side (pad::grip_step with the cinema flag). Pure header: g++ on Linux, no Windows, no game.
// Run: tests/odsword/run.sh (step 7).
#include <cmath>
#include <cstdint>
#include <cstdio>

#include "ffxvr_pad.h"

static int g_fail = 0, g_n = 0;
static void check(bool ok, const char* what) { g_n++; if (!ok) g_fail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
static bool near(float a, float b, float tol) { return std::fabs(a - b) <= tol; }

/// One step every 1/90 s. The hands at x = -half / +half (m), the sticks and the clicks as set.
struct Run {
    pad::CinemaGrab g; pad::CinemaGrabCfg c; pad::CinemaGrabIn in;
    float width = 8.f, dist = 5.2f; int ev_or = 0, commits = 0, begins_l = 0, begins_r = 0, resizes = 0;
    Run() { in.up = true; in.pose_ok[0] = in.pose_ok[1] = true; span(0.4f); g.step(c, in, 1.f / 90.f, &width, &dist); }   // the controllers were there, grips open
    void span(float s) { in.p[0][0] = -0.5f * s; in.p[1][0] = 0.5f * s; in.p[0][1] = in.p[1][1] = 1.2f; in.p[0][2] = in.p[1][2] = -0.4f; }
    void run(float seconds) {
        const int n = static_cast<int>(seconds * 90.f + 0.5f);
        for (int i = 0; i < n; ++i) {
            const int ev = g.step(c, in, 1.f / 90.f, &width, &dist);
            ev_or |= ev;
            if (ev & pad::CG_COMMIT) commits++;
            if (ev & pad::CG_BEGIN_L) begins_l++;
            if (ev & pad::CG_BEGIN_R) begins_r++;
            if (ev & pad::CG_RESIZE) resizes++;
        }
    }
};

int main() {
    {   Run r; r.run(0.1f); r.in.grip[1] = true; r.run(0.1f);
        const bool began = r.begins_r == 1 && r.g.hold[1] && r.g.stick_hold[1] && r.commits == 0;
        r.in.stick[1][1] = 1.f; r.run(1.f); const float d1 = r.dist;
        r.in.stick[1][1] = 0.f; r.run(0.1f); r.in.grip[1] = false; r.run(0.05f);
        check(began && near(d1, 6.2f, 0.02f) && near(r.dist, d1, 1e-6f) && r.commits == 1 && r.g.used[1] && !r.g.hold[1] && !r.g.stick_hold[1] && r.width == 8.f,
              "right grip + stick up 1 s: the screen 1 m farther (1 m/s), one commit at the release, the width untouched"); }
    {   Run r; r.in.grip[0] = true; r.run(0.1f); r.in.stick[0][1] = -1.f; r.run(6.f); r.in.grip[0] = false; r.in.stick[0][1] = 0.f; r.run(0.05f);
        check(r.dist == 1.f && r.commits == 1 && r.begins_l == 1, "left grip + stick down 6 s: nearer, held at the 1 m minimum, one commit"); }
    {   Run r; r.dist = 11.9f; r.in.grip[1] = true; r.in.stick[1][1] = 1.f; r.run(1.f); r.in.grip[1] = false; r.in.stick[1][1] = 0.f; r.run(0.05f);
        check(r.dist == 12.f && r.commits == 1, "farther: held at the 12 m maximum"); }
    {   Run r; r.in.grip[1] = true; r.run(0.05f); r.in.stick[1][1] = 0.6f; r.run(0.5f); const float half = r.dist - 5.2f;
        r.in.stick[1][1] = 0.f; r.in.grip[1] = false; r.run(0.05f);
        check(near(half, 0.5f * 0.5f, 0.02f), "half deflection past the dead zone: half the rate ((0.6 - 0.2) / 0.8 x 1 m/s x 0.5 s = 0.25 m)"); }
    {   Run r; r.in.grip[1] = true; r.in.stick[1][1] = 0.15f; r.run(1.f); r.in.grip[1] = false; r.in.stick[1][1] = 0.f; r.run(0.05f);
        check(r.dist == 5.2f && r.commits == 0 && !r.g.used[1] && !r.g.click_hold[1], "a stick inside the dead zone: nothing moves, nothing used, no commit"); }
    {   Run r; r.width = 4.f; r.in.grip[0] = true; r.run(0.1f); r.in.grip[1] = true; r.run(0.1f);
        const bool started = r.resizes == 1 && r.g.resize && near(r.g.d0, 0.4f, 1e-5f);
        r.span(0.8f); r.run(0.1f); const float w2 = r.width;
        r.in.stick[0][1] = 1.f; r.run(0.5f); const float dist_during = r.dist; r.in.stick[0][1] = 0.f;
        r.in.grip[0] = false; r.run(0.05f); const int commits_at_release = r.commits; const bool right_on = r.g.hold[1] && !r.g.resize;
        r.in.grip[1] = false; r.run(0.05f);
        check(started && near(w2, 8.f, 1e-4f) && dist_during == 5.2f && commits_at_release == 1 && right_on && r.commits == 1 && r.g.used[0] && r.g.used[1],
              "both grips, the hands from 0.4 to 0.8 m apart: 4 m -> 8 m wide, the sticks idle meanwhile, saved when the left lets go, the right goes on alone"); }
    {   Run r; r.width = 8.f; r.in.grip[0] = r.in.grip[1] = true; r.run(0.1f); r.span(1.2f); r.run(0.1f); r.in.grip[0] = r.in.grip[1] = false; r.run(0.05f);
        check(r.width == 16.f && r.commits == 1, "stretched three times: held at the 16 m maximum, one commit"); }
    {   Run r; r.width = 8.f; r.in.grip[0] = r.in.grip[1] = true; r.run(0.1f); r.span(0.01f); r.run(0.1f); r.in.grip[0] = r.in.grip[1] = false; r.run(0.05f);
        check(r.width == 1.f, "squished together: held at the 1 m minimum"); }
    {   Run r; r.span(0.02f); r.in.grip[0] = r.in.grip[1] = true; r.run(0.1f); const bool waited = !r.g.resize && r.width == 8.f;
        r.span(0.1f); r.run(0.05f); const bool from_there = r.g.resize && near(r.g.d0, 0.1f, 1e-5f) && near(r.width, 8.f, 1e-4f);
        r.span(0.2f); r.run(0.05f);
        check(waited && from_there && near(r.width, 16.f, 1e-3f), "hands 2 cm apart: no resize until 5 cm, then the ratio to the span where it began"); }
    {   Run r; r.width = 4.f; r.in.grip[0] = r.in.grip[1] = true; r.run(0.1f); r.in.pose_ok[1] = false; r.span(2.f); r.run(0.2f); const float w_lost = r.width;
        r.in.pose_ok[1] = true; r.span(0.6f); r.run(0.05f);
        check(w_lost == 4.f && near(r.width, 6.f, 1e-4f) && r.g.resize, "a pose lost mid-resize: the width waits, then follows again (same start)"); }
    {   Run r; r.in.up = false; r.in.grip[1] = true; r.run(0.2f); r.in.up = true; r.in.stick[1][1] = 1.f; r.run(0.5f);
        check(r.begins_r == 0 && !r.g.hold[1] && r.dist == 5.2f && !r.g.stick_hold[1], "a grip already held when the screen comes up is not taken (no grab, the stick stays the game's)"); }
    {   Run r; r.in.grip[1] = true; r.run(0.1f); r.in.stick[1][1] = 1.f; r.run(0.3f); r.in.up = false; r.run(0.02f);
        check(!r.g.hold[1] && r.commits == 1 && r.g.stick_hold[1], "the screen goes away mid-grab: the grab ends and commits; the pushed stick stays held back"); }
    {   Run r; r.in.grip[1] = true; r.run(0.1f); r.in.stick[1][1] = 1.f; r.run(0.2f); r.in.grip[1] = false; r.run(0.1f); const bool held = r.g.stick_hold[1];
        r.in.stick[1][1] = 0.4f; r.run(0.05f); const bool still = r.g.stick_hold[1]; r.in.stick[1][1] = 0.1f; r.run(0.02f);
        check(held && still && !r.g.stick_hold[1], "let go with the stick pushed: the stick stays held back from the game until it is centred"); }
    {   Run r; r.in.grip[1] = true; r.run(0.1f); r.in.stick[1][1] = 1.f; r.in.click[1] = true; r.run(0.1f); const bool masked = r.g.click_hold[1];
        r.in.grip[1] = false; r.in.stick[1][1] = 0.f; r.run(0.1f); const bool after = r.g.click_hold[1]; r.in.click[1] = false; r.run(0.02f);
        check(masked && after && !r.g.click_hold[1], "a stick that moved the screen and clicked: its click masked (no view chord), until both the grip and the click are let go"); }
    {   Run r; r.in.grip[1] = true; r.run(0.1f); r.in.click[1] = true; r.run(0.1f);
        check(!r.g.click_hold[1] && !r.g.used[1], "an unused grab: its click is not masked (the view chord and the cinema chord still work over the screen)"); }
    {   Run r; r.in.grip[1] = true; r.in.stick[1][1] = 1.f; r.run(0.3f); r.in.grip[1] = false; r.in.stick[1][1] = 0.f; r.run(0.05f); const bool used = r.g.used[1];
        r.in.grip[1] = true; r.run(0.02f);
        check(used && !r.g.used[1] && r.g.hold[1], "used stays set after the release (for the release's verdict) and clears at the next squeeze"); }
    {   pad::CinemaGrab g; pad::CinemaGrabCfg c; pad::CinemaGrabIn in; in.up = true; in.grip[0] = true; float w = 8.f, d = 5.2f;
        const int ev = g.step(c, in, 0.011f, &w, &d);
        check(ev == 0 && !g.hold[0], "the first step makes no press edge (a grip held when the controllers come back is not taken)"); }
    // the quick-squeeze side: grip_step with the cinema flag
    {   pad::GripTap t; pad::GripCfg c; c.mode = pad::G_OFF; pad::GripSample s; s.cinema = true; s.pose_ok = true;
        int r0 = pad::grip_step(t, c, s, 1000);
        s.down = true; int r1 = pad::grip_step(t, c, s, 1011); s.down = false; int r2 = pad::grip_step(t, c, s, 1100);
        check(!(r0 & pad::GT_PASS) && !(r1 & pad::GT_PASS) && t.defer && (r2 & pad::GT_FIRE) && t.last == pad::GV_SENT && !(r2 & pad::GT_RESTORE),
              "cinema up, even with grip_lbrb=0: a new squeeze is not passed at once; a quick unused one is LB / RB at its release (no grab nudge to undo)"); }
    {   pad::GripTap t; pad::GripCfg c; pad::GripSample s; s.cinema = true; s.pose_ok = true; s.down = true;
        pad::grip_step(t, c, s, 1000); s.used = true; pad::grip_step(t, c, s, 1050); s.used = true; s.down = false; int r = pad::grip_step(t, c, s, 1100);
        check(!(r & pad::GT_FIRE) && t.last == pad::GV_GRAB, "a quick squeeze that moved the screen: no LB / RB (verdict: the 3D cinema screen's grab)"); }
    {   pad::GripTap t; pad::GripCfg c; c.mode = pad::G_BATTLE_GRAB; pad::GripSample s; s.cinema = false; s.down = true;
        int r = pad::grip_step(t, c, s, 1000);
        check((r & pad::GT_PASS) && !t.defer, "cinema down (field, first person): the grip is LB / RB at once, as before"); }
    printf("%d checks, %d failed\n", g_n, g_fail);
    return g_fail ? 1 : 0;
}
