// SPDX-License-Identifier: MIT
// s3text_test.cpp -- the game's text on the 3D cinema screen (ffxvr_s3text.h, cinema-subs): when the cinema view splits the UI
// pass off, and where the text layer's two quads go so the eyes converge the text in front of the nearest thing the picture
// may show. Pure header: g++ on Linux, no Windows, no game. Run: tests/odsword/run.sh (step 9).
#include <cmath>
#include <cstdio>

#include "ffxvr_s3text.h"

static int g_fail = 0, g_n = 0;
static void check(bool ok, const char* what) { g_n++; if (!ok) g_fail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
static bool near(float a, float b, float tol) { return std::fabs(a - b) <= tol; }

/// Two eyes at x = -e/2 and +e/2, z = 0, looking down -z at a screen whose surface is the plane z = -D. The left eye sees a
/// point of the text at x = xl on that plane, the right eye at x = xr: where do the two rays meet? (x, distance from the eyes)
static void converge(float e, float D, float xl, float xr, float* x, float* z) {
    // ray L: (-e/2, 0) + t (xl + e/2, -D); ray R: (e/2, 0) + s (xr - e/2, -D). Same depth means t = s; equal x:
    // -e/2 + t (xl + e/2) = e/2 + t (xr - e/2)  ->  t = e / (xl - xr + e)
    const float t = e / (xl - xr + e);
    *x = -0.5f * e + t * (xl + 0.5f * e); *z = t * D;
}

int main() {
    // split: where the cinema view splits the UI pass off
    check(s3t::split(s3t::M_SCREEN, true, false) && s3t::split(s3t::M_SCREEN, false, false), "on the screen: the UI pass is split off, with or without the floating panel on");
    check(!s3t::split(s3t::M_SCREEN, true, true), "on the screen: not while the slow-GPU guard has the UI split off (the text stays in the picture)");
    check(s3t::split(s3t::M_PANEL, true, false) && !s3t::split(s3t::M_PANEL, false, false) && !s3t::split(s3t::M_PANEL, false, true), "on the floating panel: only while the panel is on");
    check(!s3t::split(s3t::M_PICTURE, true, false) && !s3t::split(s3t::M_PICTURE, false, false), "in the picture: never split (today's behaviour)");
    check(s3t::split(7, true, false) && s3t::split(-1, false, false), "an unknown mode acts as \"on the screen\"");

    // place: the owner's screen (8 m wide at 5.2 m, max pop-out 0.1 %), 64 mm eyes
    const float e = 0.064f;
    {   const s3t::Place p = s3t::place(8.f, 5.2f, 0.001f, 0.f, e);
        check(near(p.disparity, 0.008f, 1e-5f) && near(p.shift, 0.004f, 1e-5f) && near(p.z_text, p.z_pop, 1e-5f),
              "front 0: the text exactly at the pop-out limit (8 mm crossed on an 8 m screen at 0.1 %)");
        check(near(p.z_pop, 5.2f * 64.f / 72.f, 1e-4f), "the pop-out limit's distance: 4.62 m for 8 mm on a 5.2 m screen"); }
    {   const s3t::Place p = s3t::place(8.f, 5.2f, 0.001f, s3t::k_front_default, e);
        float x, z; converge(e, 5.2f, +p.shift, -p.shift, &x, &z);   // the left eye's quad moved right, the right eye's left
        check(near(z, p.z_text, 1e-4f) && near(z, p.z_pop - 0.3f, 1e-4f) && near(x, 0.f, 1e-6f),
              "the default 0.3 m: the two quads converge the text 0.3 m in front of the pop-out limit, straight ahead");
        check(p.disparity > 0.0125f && p.disparity < 0.0135f, "... about 13 mm of crossed disparity on the 8 m screen (0.14 deg at 5.2 m)");
        // the text's rectangle: its edges converge at the same depth, so it keeps the screen's angle (lines up with the picture)
        float xe, ze; converge(e, 5.2f, 4.f + p.shift, 4.f - p.shift, &xe, &ze);
        check(near(ze, p.z_text, 1e-4f) && near(xe / ze, 4.f / 5.2f, 1e-5f), "the text's right edge: the same depth, the screen's right edge seen from between the eyes"); }
    {   // a point of the picture at the pop-out limit: auto depth keeps the nearest character's crossed disparity under max_pop x
        // width; it converges at z_pop, behind (farther than) the text for any front > 0
        const s3t::Place p = s3t::place(8.f, 5.2f, 0.001f, 0.3f, e);
        float x, z; converge(e, 5.2f, 0.004f, -0.004f, &x, &z);
        check(near(z, p.z_pop, 1e-4f) && z > p.z_text, "the nearest the picture may come converges at z_pop, behind the text"); }
    {   float last = 1e9f; bool mono = true, never_behind = true;
        for (float f = 0.f; f <= 2.f; f += 0.05f) {
            const s3t::Place p = s3t::place(8.f, 5.2f, 0.001f, f, e);
            if (!(p.z_text <= last + 1e-6f)) mono = false;
            if (p.z_text > p.z_pop + 1e-5f || p.disparity < 0.008f - 1e-6f) never_behind = false;
            last = p.z_text;
        }
        check(mono && never_behind, "more front, nearer text; never behind the pop-out limit"); }
    {   const s3t::Place p = s3t::place(8.f, 5.2f, 0.001f, 1e9f, e);
        check(near(p.z_text, s3t::place(8.f, 5.2f, 0.001f, s3t::k_front_max, e).z_text, 1e-6f), "front is clamped at 2 m"); }
    {   // a big front: the text stops at half the pop-out's distance (disparity under e + 2 x the pop-out's)
        const s3t::Place p = s3t::place(2.5f, 2.5f, 0.025f, 2.f, e);
        check(near(p.z_text, 0.5f * p.z_pop, 1e-5f) && p.z_text > s3t::k_near_min && p.disparity <= e + 2.f * 0.025f * 2.5f + 1e-5f,
              "front 2 m on the code defaults' screen: the text no nearer than half the pop-out's distance (0.63 m)"); }
    {   // cinema-subs review: the comfort floor. A 1 m screen at 1 m (2.5 %): the limit at 0.72 m, the text at 0.5 m, not 0.42 m
        const s3t::Place p = s3t::place(1.f, 1.f, 0.025f, 0.3f, e);
        check(p.z_pop > s3t::k_near_min && near(p.z_text, s3t::k_near_min, 1e-5f), "a 1 m screen at 1 m: the text no nearer than 0.5 m");
        // an 8 m screen pulled to 2 m with 2.5 %: the limit itself is at 0.48 m; the text sits at it (was 0.24 m)
        const s3t::Place q = s3t::place(8.f, 2.f, 0.025f, 0.3f, e);
        check(q.z_pop < s3t::k_near_min && near(q.z_text, q.z_pop, 1e-5f) && near(q.disparity, 0.2f, 1e-4f), "a limit nearer than 0.5 m: the text at the limit, not in front of it");
        const s3t::Place r = s3t::place(2.5f, 1.f, 0.06f, 2.f, e);
        check(near(r.z_text, r.z_pop, 1e-5f) && r.disparity <= e + 2.f * 0.06f * 2.5f + 1e-5f, "a 1 m screen with 6 % pop-out: the text at the limit (0.30 m), its disparity bounded"); }
    {   // every screen the grab allows (1..16 m wide, 1..12 m away), every eye distance 50..80 mm, pop-out 0..6 %, front 0..2 m:
        // the text between the viewer and the screen, never behind the limit, crossed (never asks the eyes to diverge), never
        // nearer than the floor or half the limit, and the two quads' shift converges exactly there
        bool ok = true; int n = 0;
        for (int wi = 0; wi <= 30; ++wi) for (int di = 0; di <= 22; ++di) for (int ei = 0; ei <= 6; ++ei) for (int pi = 0; pi <= 12; ++pi) for (int fi = 0; fi <= 8; ++fi) {
            const float W = 1.f + 0.5f * wi, D = 1.f + 0.5f * di, E = 0.05f + 0.005f * ei, P = 0.005f * pi, F = 0.25f * fi;
            const s3t::Place p = s3t::place(W, D, P, F, E); ++n;
            const float lo = p.z_pop < s3t::k_near_min ? p.z_pop : (0.5f * p.z_pop > s3t::k_near_min ? 0.5f * p.z_pop : s3t::k_near_min);
            float x, z; converge(E, D, p.shift, -p.shift, &x, &z);
            if (!(p.z_text > 0.f && p.z_text <= p.z_pop + 1e-5f && p.z_pop <= D + 1e-5f && p.shift >= 0.f && p.disparity >= P * W - 1e-6f
                  && p.z_text >= lo - 1e-5f && p.disparity <= E + 2.f * P * W + 1e-4f && near(z, p.z_text, 1e-4f * D))) ok = false;
        }
        char what[160]; snprintf(what, sizeof(what), "the grab's whole range (%d cases): in front of the screen, not nearer than the floor, crossed, the quads converge there", n);
        check(ok, what); }
    {   const s3t::Place p = s3t::place(2.5f, 2.5f, 0.f, 0.f, e);
        check(near(p.disparity, 0.f, 1e-7f) && near(p.z_text, 2.5f, 1e-5f), "no pop-out, front 0: the text on the screen's surface"); }
    {   const s3t::Place p = s3t::place(2.5f, 2.5f, 0.025f, 0.5f, e);   // the code defaults: 2.5 x 2.5 m, 2.5 %
        float x, z; converge(e, 2.5f, p.shift, -p.shift, &x, &z);
        check(near(z, 2.5f * 64.f / (64.f + 62.5f) - 0.5f, 1e-4f), "the code defaults (2.5 m screen at 2.5 m, 2.5 %): the text 0.5 m in front of 1.26 m"); }
    {   const s3t::Place a = s3t::place(8.f, 5.2f, 0.001f, 0.5f, 0.07f), b = s3t::place(8.f, 5.2f, 0.001f, 0.5f, 0.2f);
        float x, z; converge(0.07f, 5.2f, a.shift, -a.shift, &x, &z);
        check(near(z, a.z_text, 1e-4f) && near(b.z_pop, 5.2f * 64.f / 72.f, 1e-4f), "the headset's own eye distance is used (70 mm); an implausible one (200 mm) is 64 mm"); }
    {   const float nan = std::nanf("");
        const s3t::Place p = s3t::place(nan, nan, nan, nan, nan);
        check(std::isfinite(p.shift) && std::isfinite(p.z_text) && near(p.z_text, 2.5f, 1e-5f) && near(p.shift, 0.f, 1e-7f), "nothing finite in: the 2.5 m screen, no pop-out, no front");
        const s3t::Place q = s3t::place(-3.f, 0.f, -1.f, -1.f, 0.f);
        check(std::isfinite(q.shift) && q.shift >= 0.f && q.z_text > 0.f, "negative or zero in: safe values, the text never behind the screen"); }
    printf("%d checks, %d failed\n", g_n, g_fail);
    return g_fail ? 1 : 0;
}
