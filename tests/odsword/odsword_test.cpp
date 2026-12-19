// SPDX-License-Identifier: MIT
// odsword_test.cpp -- the real sword in the overdrive windows (ffxvr_odsword.h, od-sword2, 19 Dec 2026) and what it rests on in
// ffxvr_wpnh.h, ffxvr_odtarget.h and ffxvr_odvis.h. Pure headers only: g++ on Linux, no Windows, no game. Run: tests/odsword/run.sh
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <initializer_list>

#include "ffxvr_carry.h"
#include "ffxvr_odsword.h"
#include "ffxvr_odtarget.h"

using odg::V3; using odg::v3; using odg::dot; using odg::len;

static int g_fail = 0, g_n = 0;
static void check(bool ok, const char* what) { g_n++; if (!ok) g_fail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
static bool near3(V3 a, V3 b, float e) { return len(a - b) <= e; }
static float frand(unsigned& s, float lo, float hi) { s = s * 1664525u + 1013904223u; return lo + (hi - lo) * static_cast<float>((s >> 8) & 0xFFFFFF) / 16777215.f; }
static void quat_axis(V3 ax, float ang, float* q) { const V3 a = odv::norm(ax); const float s = std::sin(0.5f * ang); q[0] = a.x * s; q[1] = a.y * s; q[2] = a.z * s; q[3] = std::cos(0.5f * ang); }

// two tuned grips (x y z cm, a b c deg, blade cm), as a player's ini holds them
static const float k_tidus[7] = { 1.4f, -0.1f, 0.f, 71.f, -18.f, -139.f, 100.f };
static const float k_auron[7] = { 3.5f, 0.1f, 0.f, 68.f, -20.f, -122.f, 120.f };

// -- the axis table against the seeds ----------------------------------------------------------------------------------------------
static void test_axes() {
    for (int c = 0; c < wpnh::k_chr_n; ++c) {
        const bool sword = c == 0 || c == 2;
        char w[96]; snprintf(w, sizeof(w), "chr %d: %s", c, sword ? "a sword, its axis the seed's (the model direction on the grip's -Z)" : "no sword");
        bool ok = ods::has_sword(c) == sword;
        if (sword) {
            float a[3], ex[3]; ods::axis_from_seed(wpnh::k_seed[c], a, ex);
            ok = ok && a[0] == ods::k_model[c].axis[0] && a[1] == ods::k_model[c].axis[1] && a[2] == ods::k_model[c].axis[2];
            const float off = std::acos(ex[0] * a[0] + ex[1] * a[1] + ex[2] * a[2]) * 57.29578f;
            ok = ok && off < 20.f;
            printf("      %s: the seed puts the model's %s on the grip's -Z, %.1f deg off\n", ods::k_model[c].name, ods::axis_name(ods::k_model[c].axis), static_cast<double>(off));
        }
        check(ok, w);
    }
    check(std::strcmp(ods::axis_name(ods::k_model[0].axis), "+x") == 0 && std::strcmp(ods::axis_name(ods::k_model[2].axis), "+x") == 0, "both swords: the model's +x");
    check(wpnh::k_seed[0][5] == -94.f, "Tidus's seed: c -94 (the draw's frame, a quarter turn about z from his weapon bone's 176)");
}

// -- the axis table and the seeds against measurements written down by hand --------------------------------------------------------
// Nothing below comes from the code under test. From the idle dumps of the owner's 19 Dec log, rounded to three digits:
//   bone_in_hand  the weapon bone's x, y, z axes (the columns) in the hand bone's frame;
//   draw_in_bone  the axes of the frame the weapon's draws use (the columns) in the weapon bone's frame: Tidus's sword (w006) is
//                 drawn a quarter turn about z from its bone (the draw's x, y, z on the bone's +y, -x, +z), Auron's (w022) in its
//                 bone's own frame.
// The hand bone's frame (the dumped skeletons share it): x along the hand, y the knuckle row, z the palm's normal. A fist holds a
// hilt along the knuckle row with the blade out of the thumb's side: the hand's -y. The grip frame takes the hand's x, y, z to
// +X, +Z, -Y (ffxvr_wpnh.h's M, written out here), so that side is the grip's -Z.
struct Measured { int chr; float bone_in_hand[9], draw_in_bone[9]; };   // row-major 3 x 3
static const Measured k_measured[2] = {
    { 0, { -0.997f, -0.068f, 0.006f,   0.069f, -0.994f, 0.087f,   0.000f, 0.087f, 0.997f }, { 0.f, -1.f, 0.f,   1.f, 0.f, 0.f,   0.f, 0.f, 1.f } },
    { 2, { -0.240f, 0.693f, -0.681f,  -0.965f, -0.245f, 0.093f,  -0.103f, 0.677f, 0.728f }, { 1.f, 0.f, 0.f,   0.f, 1.f, 0.f,   0.f, 0.f, 1.f } },
};
static void mul3(const float* A, const float* B, float* C) { for (int r = 0; r < 3; ++r) for (int c = 0; c < 3; ++c) C[r * 3 + c] = A[r * 3] * B[c] + A[r * 3 + 1] * B[3 + c] + A[r * 3 + 2] * B[6 + c]; }
static float rot_angle_deg(const float* A, const float* B) {   // the angle of A B^T
    float tr = 0.f; for (int i = 0; i < 9; ++i) tr += A[i] * B[i];
    const float c = 0.5f * (tr - 1.f); return std::acos(c > 1.f ? 1.f : c < -1.f ? -1.f : c) * 57.29578f;
}
static void grip_rot(const float* g, float* R) { float m[12]; wpnh::grip_matrix(g, m); for (int r = 0; r < 3; ++r) for (int c = 0; c < 3; ++c) R[r * 3 + c] = m[r * 4 + c]; }
static void test_measured() {
    const float M[9] = { 1.f, 0.f, 0.f,   0.f, 0.f, -1.f,   0.f, 1.f, 0.f };   // the hand bone's frame in the grip frame
    for (const Measured& k : k_measured) {
        float dh[9]; mul3(k.bone_in_hand, k.draw_in_bone, dh);   // the draw's axes (columns) in the hand bone
        // the draw axis on the hand's -y
        int best = 0; float bd = -2.f; int sign = 1;
        for (int a = 0; a < 3; ++a) for (int sg = -1; sg <= 1; sg += 2) { const float d = static_cast<float>(sg) * -dh[3 + a]; if (d > bd) { bd = d; best = a; sign = sg; } }
        float want[3] = { 0.f, 0.f, 0.f }; want[best] = static_cast<float>(sign);
        const float* have = ods::k_model[k.chr].axis;
        char w[200]; snprintf(w, sizeof(w), "%s: measured, the draw's %s lies along the fist on the thumb's side (%.1f deg off): k_model says %s", ods::k_model[k.chr].name, ods::axis_name(want),
                              static_cast<double>(std::acos(bd > 1.f ? 1.f : bd) * 57.29578f), ods::axis_name(have));
        check(bd > 0.9f && want[0] == have[0] && want[1] == have[1] && want[2] == have[2] && want[0] == 1.f, w);
        // the seed is that hold: M x the draw's frame in the hand
        float expect[9], seed[9]; mul3(M, dh, expect); grip_rot(wpnh::k_seed[k.chr], seed);
        const float off = rot_angle_deg(seed, expect);
        snprintf(w, sizeof(w), "%s: the seed's rotation is the measured hold of the draw's frame (%.1f deg apart)", ods::k_model[k.chr].name, static_cast<double>(off));
        check(off < 3.f, w);
    }
    const float old_tidus[7] = { 1.4f, 0.f, 0.f, 0.f, -5.f, 176.f, 100.f };
    float dh[9], expect[9], seed[9]; mul3(k_measured[0].bone_in_hand, k_measured[0].draw_in_bone, dh); mul3(M, dh, expect); grip_rot(old_tidus, seed);
    const float off = rot_angle_deg(seed, expect);
    char w[160]; snprintf(w, sizeof(w), "Tidus's old seed (c 176) is %.0f deg from the measured hold: the quarter turn this check would have caught", static_cast<double>(off));
    check(off > 85.f && off < 95.f, w);
}

// -- the line is the sword as drawn ----------------------------------------------------------------------------------------------------
static void test_line() {
    unsigned s = 12345u; bool all = true; float worst = 0.f;
    for (int i = 0; i < 2000; ++i) {
        const int chr = (i & 1) ? 2 : 0;
        float g[7] = { frand(s, -30.f, 30.f), frand(s, -30.f, 30.f), frand(s, -30.f, 30.f), frand(s, -180.f, 180.f), frand(s, -180.f, 180.f), frand(s, -180.f, 180.f), frand(s, 0.f, 250.f) };
        if (i == 0) std::memcpy(g, k_tidus, sizeof(g));
        if (i == 1) std::memcpy(g, k_auron, sizeof(g));
        const ods::Line l = ods::line_of(g, chr);
        float m[12]; wpnh::grip_matrix(g, m);   // the matrix carry draws the weapon with
        bool lg = false; const float L = ods::blade_len(g, chr, &lg);
        const float* a = ods::k_model[chr].axis;
        // the model point L along the blade axis, as that matrix places it in the grip frame
        const V3 mp = v3(a[0] * L, a[1] * L, a[2] * L);
        const V3 drawn = v3(m[0] * mp.x + m[1] * mp.y + m[2] * mp.z + m[3], m[4] * mp.x + m[5] * mp.y + m[6] * mp.z + m[7], m[8] * mp.x + m[9] * mp.y + m[10] * mp.z + m[11]);
        const float e = len(l.at(L) - drawn); if (e > worst) worst = e;
        if (!l.ok || e > 2e-4f || !near3(l.o, v3(m[3], m[7], m[11]), 1e-6f) || std::fabs(len(l.d) - 1.f) > 1e-4f) all = false;
        if (lg != (g[6] >= 5.f) || std::fabs(L - (lg ? g[6] * 0.01f : ods::k_model[chr].len)) > 1e-6f) all = false;
        // in the XR space of a pose: the same points under the grip pose
        float q[4]; quat_axis(v3(frand(s, -1.f, 1.f), frand(s, -1.f, 1.f), frand(s, -1.f, 1.f) + 1.5f), frand(s, -3.f, 3.f), q);
        const V3 p = v3(frand(s, -1.f, 1.f), frand(s, 0.f, 2.f), frand(s, -1.f, 1.f));
        const ods::Line x = ods::to_xr(l, p, q);
        if (!x.ok || !near3(x.at(L), p + odv::qrot(q, drawn), 1e-3f) || !near3(x.o, p + odv::qrot(q, l.o), 1e-4f)) all = false;
    }
    printf("      2000 grips: the line's point at the blade's length against the drawn model's tip: worst %.2g m\n", static_cast<double>(worst));
    check(all, "line_of = the tuned grip's own matrix on the model's blade axis, from the weapon's root (2000 random grips, both swords); to_xr follows the grip pose");
    check(!ods::line_of(k_tidus, 1).ok && !ods::line_of(nullptr, 0).ok, "no line for a character without a sword, or without a grip");
    float bad[7]; std::memcpy(bad, k_tidus, sizeof(bad)); bad[4] = NAN;
    check(!ods::line_of(bad, 0).ok, "no line for a grip that is not finite");
    float q0[4] = { 0.f, 0.f, 0.f, 0.f };
    check(!ods::to_xr(ods::line_of(k_tidus, 0), v3(0.f, 1.f, 0.f), q0).ok, "to_xr: not ok without a usable grip quaternion");
    float sh[7]; std::memcpy(sh, k_auron, sizeof(sh)); sh[6] = 3.f;
    bool lg = true; check(std::fabs(ods::blade_len(sh, 2, &lg) - 1.20f) < 1e-6f && !lg, "a blade value under 5 cm: the built-in length (Auron 120 cm)");
    check(ods::hit_end(0.06f, 1.20f) == 1.20f && std::fabs(ods::hit_end(0.06f, 0.10f) - 0.26f) < 1e-6f && ods::hit_end(0.06f, 9.f) == 3.f, "hit_end: the tip, at least 20 cm past the start, at most 3 m");
    check(ods::k_swing_m == 0.60f && ods::swing_s(0.05f, 1.f) == 0.60f && ods::swing_s(0.05f, 0.30f) == 0.30f && ods::swing_s(0.70f, 1.f) == 0.70f, "swing_s: 60 cm from the root, within the segment");
    char d[200]; const ods::Line la = ods::line_of(k_auron, 2);
    ods::describe(d, sizeof(d), 2, la, ods::blade_len(k_auron, 2), true);
    printf("      %s\n", d);
    check(std::strcmp(d, "Auron's sword as drawn: model +x from (3.5 0.1 0.0) cm along (0.07 -0.60 -0.80), grip frame, 37 deg off its -Z; tip 120 cm (the grip's blade value)") == 0, "describe: the line's words");
    char t[240]; const ods::Line lt = ods::line_of(k_tidus, 0); ods::describe(t, sizeof(t), 0, lt, ods::blade_len(k_tidus, 0), true);
    printf("      %s\n", t);
    check(std::strlen(t) < 199 && std::strstr(t, "Tidus's sword as drawn: model +x") == t, "describe: Tidus's fits 200 bytes");
}

// -- the weapon-hands rule through an overdrive: held as before it, a window counted ---------------------------------------------------------
static wpnh::Push push_of(int chr, int motion, int cflags) {
    wpnh::Push p; std::memset(&p, 0, sizeof(p));
    p.bytes = static_cast<int32_t>(sizeof(p)); p.flags = wpnh::F_ON | wpnh::F_OD | wpnh::F_SWORD; p.battle = 1; p.chr = chr; p.motion = motion; p.idle = 0x10;
    p.cflags = wpnh::C_RIDES | cflags; p.root[0] = 12.f; p.root[1] = 0.f; p.root[2] = -30.f;
    for (int h = 0; h < 2; ++h) {
        wpnh::Hand& x = p.h[h]; x.slot = 16 + h; x.model = 0x1000u + static_cast<uint32_t>(h); x.model_id = 0x4016 + h; x.hide = 0; x.alpha = 1.f; x.attached = 1;
        x.nkeys = 3; x.kslot = x.slot; x.kmodel = x.model; x.kmodel_id = x.model_id; x.kbattle = 1; x.navoid = 0;
    }
    return p;
}
static void test_rule(int chr, const char* name) {
    wpnh::Rule r; double t = 100.0; const double dt = 1.0 / 90.0;
    bool held = true, latched_all = true; float w_min = 1.f; int frames_latched = 0; wpnh::Out o;
    auto run = [&](int motion, int cflags, int od, int n, bool in_od) {
        for (int i = 0; i < n; ++i) {
            o = r.step(push_of(chr, motion, cflags), t, od, true); t += dt;
            if (in_od) { if (o.w[0] < w_min) w_min = o.w[0]; if (!o.latched) latched_all = false; else frames_latched++; if (o.why != wpnh::W_NONE) held = false; }
        }
    };
    run(0x10, 0, 0, 180, false);                         // idle: taken into the hand
    const bool taken = o.w[0] >= 1.f && !o.latched;
    run(0x78, wpnh::C_ODCMD, 0, 30, true);               // the overdrive's skill motion, his command his overdrive: the latch
    run(0x79, wpnh::C_ODCMD, 0, 21, true);
    run(chr == 2 ? 0xB0 : 0x79, wpnh::C_ODCMD, 0, 130, true);   // Auron's stance, the window not open yet
    run(chr == 2 ? 0xB0 : 0x79, wpnh::C_ODCMD, 3, 5, true);     // the window opens
    run(chr == 2 ? 0xB0 : 0x79, wpnh::C_ODCMD, 4, 600, true);   // the input window
    run(chr == 2 ? 0xB0 : 0x79, wpnh::C_ODCMD, 5, 30, true);    // the result
    o = r.step(push_of(chr, chr == 2 ? 0xB1 : 0x79, wpnh::C_ODCMD), t, 0, true); t += dt;   // the word back to 0: the window ended
    char w[160];
    snprintf(w, sizeof(w), "%s: the weapon was in the hand before the overdrive, and stays there through it with weight 1 (min %.2f), latched %d frames", name, static_cast<double>(w_min), frames_latched);
    check(taken && held && latched_all && w_min >= 1.f, w);
    snprintf(w, sizeof(w), "%s: the window's end hands it back (\"%s\"), one take, one overdrive window counted (was 0: counted only for a take begun under the latch)", name, wpnh::why_name(o.why));
    check(o.why == wpnh::W_OD_END && !o.latched && r.sum.takes == 1 && r.sum.od_windows == 1 && r.sum.back[wpnh::W_OD_END] == 1, w);
}

// -- Auron's targets are cut by the sword as drawn ----------------------------------------------------------------------------------------------
struct Swing { V3 base; float y0, y1; };   // the grip's place: base + (0, y, 0), y from y0 to y1
static bool cut_one(bool sword, const Swing& sw, odt::Runner* keep = nullptr, odt::In* last = nullptr) {
    odt::Runner rn; odt::In in; in.t = 10.0; in.eye = v3(0.f, 1.6f, 0.f);
    in.hand[0].ok = false; in.hand[1].ok = true; in.hand[1].p = sw.base + v3(0.f, sw.y0, 0.f);
    const uint16_t seq[1] = { 0x4000 };   // Down
    if (!rn.start_practice(seq, 1, odg::k_auron_map, in)) return false;
    const ods::Line l = ods::line_of(k_auron, 2);
    odt::TickOut o; const int n = 24;
    for (int i = 0; i <= n; ++i) {
        in.t = 10.0 + 0.30 + i / 90.0;
        in.hand[1].p = sw.base + v3(0.f, sw.y0 + (sw.y1 - sw.y0) * static_cast<float>(i) / static_cast<float>(n), 0.f);
        in.hand[1].sword_tip = sword ? ods::blade_len(k_auron, 2) : 0.f; in.hand[1].sword = sword ? l : ods::Line();
        in.real_blade[1] = true;   // the sword is drawn in the hand either way
        rn.tick(in, o);
    }
    const bool struck = rn.r.n == 1 && rn.r.tg[0].struck;
    if (keep) *keep = rn;
    if (last) *last = in;
    return struck;
}
static void test_targets() {
    odt::Runner probe; odt::In pin; pin.t = 10.0; pin.eye = v3(0.f, 1.6f, 0.f); pin.hand[1].ok = true; pin.hand[1].p = v3(0.2f, 1.2f, -0.2f);
    const uint16_t seq[1] = { 0x4000 }; probe.start_practice(seq, 1, odg::k_auron_map, pin);
    const V3 C = probe.spot_i(0);
    const ods::Line l = ods::line_of(k_auron, 2);
    // A: the drawn blade's point 80 cm from the root passes down through the target (the grip's rotation is the identity: the grip
    //    frame is the room's). The old line (the grip's -Z) stays more than 20 cm from the target the whole way.
    const Swing a = { C - l.at(0.80f), 0.30f, -0.30f };
    // B: the old line's point 40 cm out passes down through the target; the drawn blade stays clear of it.
    const Swing b = { C - v3(0.f, 0.f, -0.40f), 0.10f, -0.50f };
    odt::Runner ra; odt::In ia;
    check(cut_one(true, a, &ra, &ia), "the sword's blade (80 cm up it) through the target: cut");
    check(ra.st.sw_n[1] > 0 && ra.st.sw_n[1] == ra.st.samples[1], "... every sample of that round measured on the real sword");
    check(!cut_one(false, a), "the same swing with the setting off (the settings' blade on the grip's -Z): no cut, the old line is elsewhere");
    check(cut_one(false, b), "the old line (40 cm out on the grip's -Z) through the target, the setting off: cut");
    check(!cut_one(true, b), "the same swing with the real sword: no cut (the sword as drawn is not on the old line)");
    // the trail and the Developer line are on the measured segment; the glowing blade's body is not drawn; nothing fades in after the round
    odt::Runner r2 = ra; odt::In i2 = ia; i2.t += 0.02;
    static odv::Vtx buf[odt::k_max_verts]; odv::Out o1; o1.v = buf; o1.max = odt::k_max_verts;
    odt::In i3 = i2; i3.hand[1].ok = false;
    static odv::Vtx buf2[odt::k_max_verts]; odv::Out o2; o2.v = buf2; o2.max = odt::k_max_verts;
    const bool ended = !ra.r.on && ra.end_real[1];
    i2.real_blade[1] = false; i2.hand[1].sword_tip = 0.f; i2.hand[1].sword = ods::Line();   // the latch has let go during the end's fade
    const int n_with = r2.build(i2, o1); odt::Runner r3 = ra; const int n_without = r3.build(i3, o2);
    check(ended && n_with == n_without && n_with > 0, "after a round fought with the real sword, the end's fade draws nothing of the settings' blade in that hand");
    // the Developer line: during a round, 18 vertices more (one glowing line) with show_line
    odt::Runner rl; odt::In il; il.t = 10.0; il.eye = v3(0.f, 1.6f, 0.f); il.hand[1].ok = true; il.hand[1].p = v3(0.2f, 1.2f, -0.2f);
    il.hand[1].sword_tip = 1.2f; il.hand[1].sword = l; il.real_blade[1] = true;
    rl.start_practice(seq, 1, odg::k_auron_map, il); odt::TickOut to; il.t += 0.2; rl.tick(il, to);
    static odv::Vtx b3[odt::k_max_verts], b4[odt::k_max_verts]; odv::Out o3, o4; o3.v = b3; o3.max = odt::k_max_verts; o4.v = b4; o4.max = odt::k_max_verts;
    odt::Runner rl2 = rl; const int base = rl.build(il, o3); il.show_line = true; const int withl = rl2.build(il, o4);
    bool on_line = withl == base + 18;
    if (on_line) {   // its vertices lie within 1 cm of the measured segment
        const V3 A = il.hand[1].p + l.at(0.06f), B = il.hand[1].p + l.at(1.2f);
        for (int i = base; i < withl; ++i) {
            const V3 P = v3(b4[i].p[0], b4[i].p[1], b4[i].p[2]); const V3 AB = B - A; float u = dot(P - A, AB) / dot(AB, AB); u = u < 0.f ? 0.f : u > 1.f ? 1.f : u;
            if (len(P - (A + AB * u)) > 0.01f) on_line = false;
        }
    }
    check(on_line, "\"show the line the hits are measured on\": one thin line on the measured segment (6 cm past the root to the tip)");
    // the blade pose itself
    float q[4]; quat_axis(v3(0.3f, 1.f, 0.2f), 1.1f, q);
    odt::HandIn hi; hi.ok = true; hi.p = v3(0.1f, 1.3f, -0.3f); std::memcpy(hi.q, q, sizeof(q)); hi.sword = l; hi.sword_tip = 1.2f;
    const odt::Geo g = odt::sword_geo(odt::geo(odt::Cfg()), 1.2f);
    const odt::Blade bl = odt::hand_blade(hi, g, true);
    const ods::Line x = ods::to_xr(l, hi.p, q);
    check(near3(odt::blade_pt(bl, g, g.s0), x.at(0.06f), 1e-4f) && near3(odt::blade_pt(bl, g, g.s1), x.at(1.2f), 1e-4f) && std::fabs(dot(bl.u, bl.d)) < 1e-4f && g.curve == 0.f,
          "hand_blade: the swept segment is the drawn blade from 6 cm past the root to the tip, straight");
    odt::Geo gp = odt::geo(odt::Cfg()); gp.pitch = 0.3f;
    const odt::Blade b0 = odt::hand_blade(hi, gp, false), b1 = odt::blade_of(hi.p, hi.q, 0.3f);
    check(near3(b0.d, b1.d, 1e-6f) && near3(b0.p, b1.p, 1e-6f), "hand_blade without the sword: the settings' blade (the grip's -Z, the pitch), as before");
    hi.sword_tip = 1.2f; odt::Geo gf = odt::geo(odt::Cfg()); gf.fist = true;
    check(!odt::sword_now(gf, hi) && odt::sword_now(odt::geo(odt::Cfg()), hi), "the fist layout ignores the sword");
}

// -- Tidus's trail and Developer line (odv) ------------------------------------------------------------------------------------------------------
static void test_odv() {
    const ods::Line l = ods::line_of(k_tidus, 0);
    odv::In in; in.win = odg::OD_TIDUS; in.inject = true; in.real_blade = true; in.sword_tip = 1.0f; in.sword_o = l.o; in.sword_d = l.d;
    float q[4]; quat_axis(v3(1.f, 0.2f, 0.f), 0.7f, q);
    in.hand[1].ok = true; in.hand[1].p = v3(0.2f, 1.1f, -0.3f); std::memcpy(in.hand[1].q, q, sizeof(q));
    in.hand[1].aim_ok = true; in.hand[1].aim_p = v3(0.2f, 1.1f, -0.35f); std::memcpy(in.hand[1].aim_q, q, sizeof(q));
    V3 tip; const bool ok = odv::Vis::sword_tip_at(in, 1, &tip);
    const ods::Line x = ods::to_xr(l, in.hand[1].p, q);
    check(ok && near3(tip, x.at(1.0f), 1e-4f), "odv: the right hand's trail point is the drawn sword's tip (not the aim ray's)");
    V3 dummy; odv::In off = in; off.sword_tip = 0.f;
    check(!odv::Vis::sword_tip_at(off, 1, &dummy) && !odv::Vis::sword_tip_at(in, 0, &dummy), "odv: no sword point without the sword, or for the left hand");
}

// -- carry: the move at the height of Auron's Bushido stance, and the draw's own camera (od-sword2 round 3) ----------------------------------
// A constant-buffer image of the skinned layout as write_camera leaves it (the view at base, the near-variant projection at +64,
// the inverse view at +256, the world family at base + 576: W, V W, W^-1, P V W, W^-1 V^-1), for a camera at `eye` with the view
// rotation rows Rn and a model at W.
static void image_of(uint8_t* img, uint32_t base, const float* eye, const float* Rn, const float* W) {
    float V[16], I[16], Pj[16] = { 0.9f, 0, 0, 0,   0, 0.84f, 0, 0,   0, 0, -1.f, -1.f,   0, 0, -1.f, 0 }, Wi[16], t[16], PV[16];
    carry::m4_identity(V); carry::m4_identity(I);
    for (int r = 0; r < 3; ++r) {
        for (int c = 0; c < 3; ++c) { V[r*4+c] = Rn[r*3+c]; I[r*4+c] = Rn[c*3+r]; }
        V[r*4+3] = -(Rn[r*3]*eye[0] + Rn[r*3+1]*eye[1] + Rn[r*3+2]*eye[2]); I[r*4+3] = eye[r];
    }
    const uint32_t wb = base + carry::k_world_off;
    std::memcpy(img + base, V, 64); std::memcpy(img + base + 64, Pj, 64); std::memcpy(img + base + 256, I, 64);
    std::memcpy(img + wb, W, 64);
    carry::m4_mul(V, W, t); std::memcpy(img + wb + 64, t, 64);
    carry::m4_inverse(W, Wi); std::memcpy(img + wb + 128, Wi, 64);
    carry::m4_mul(Pj, V, PV); carry::m4_mul(PV, W, t); std::memcpy(img + wb + 192, t, 64);
    carry::m4_mul(Wi, I, t); std::memcpy(img + wb + 256, t, 64);
}
static void rot_rows(V3 axis, float ang, float* R) { float q[4]; quat_axis(axis, ang, q); const V3 x = odv::qrot(q, v3(1, 0, 0)), y = odv::qrot(q, v3(0, 1, 0)), z = odv::qrot(q, v3(0, 0, 1));
    R[0] = x.x; R[1] = x.y; R[2] = x.z; R[3] = y.x; R[4] = y.y; R[5] = y.z; R[6] = z.x; R[7] = z.y; R[8] = z.z; }
/// One carried draw: the weapon at `wy` units up (its game root), the eye `ey` up, the grip 0.45 m in front of the eye and a
/// little down; carry's own chain (hand_target, blend_target, anchor, move_image) at full weight; then what the image holds.
static bool carry_at(float ey, float wy, float scale, char* say, size_t n) {
    static uint8_t img[1872]; std::memset(img, 0, sizeof(img));
    const uint32_t base = 64; const float eye[3] = { 26.1f, ey, -11.5f };
    float Rn[9]; rot_rows(v3(0.1f, 1.f, 0.05f), 2.6f, Rn);
    float Rw[9]; rot_rows(v3(0.7f, 0.2f, 0.4f), 1.3f, Rw);
    float W[16]; carry::m4_identity(W);
    for (int r = 0; r < 3; ++r) for (int c = 0; c < 3; ++c) W[r*4+c] = Rw[c*3+r] * scale;
    W[3] = 22.84f; W[7] = wy; W[11] = -9.95f;
    image_of(img, base, eye, Rn, W);
    // the grip: 5.1 units ahead of the eye along the view's forward (-row 2), 2 down; some hand rotation; the tuned grip of the test
    float gR[9]; rot_rows(v3(0.3f, 0.5f, 0.2f), 0.8f, gR);
    const float go[3] = { eye[0] - Rn[6] * 5.1f, eye[1] - Rn[7] * 5.1f - 2.f, eye[2] - Rn[8] * 5.1f };
    float m[12]; wpnh::grip_matrix(k_auron, m);
    float TR[9], To[3], BR[9], Bo[3], D[16]; bool tr = false;
    if (!carry::hand_target(gR, go, 11.4f, m, TR, To) || !carry::blend_target(W, TR, To, 1.f, BR, Bo) || !carry::anchor(BR, Bo, W, D, &tr)) return false;
    const unsigned got = carry::move_image(img, sizeof(img), base, 0, 0, D);
    carry::Seen s; if (!carry::seen(img, sizeof(img), base, &s)) return false;
    // where the target should be drawn: the camera's own projection of it
    float V[16], Pj[16], PV[16]; std::memcpy(V, img + base, 64); std::memcpy(Pj, img + base + 64, 64); carry::m4_mul(Pj, V, PV);
    float want[4]; for (int r = 0; r < 4; ++r) want[r] = PV[r*4]*To[0] + PV[r*4+1]*To[1] + PV[r*4+2]*To[2] + PV[r*4+3];
    const float miss = len(v3(s.moved[0] - To[0], s.moved[1] - To[1], s.moved[2] - To[2]));
    const float ndc = std::sqrt((s.clip[0] / s.clip[3] - want[0] / want[3]) * (s.clip[0] / s.clip[3] - want[0] / want[3]) + (s.clip[1] / s.clip[3] - want[1] / want[3]) * (s.clip[1] / s.clip[3] - want[1] / want[3]));
    snprintf(say, n, "blocks 0x%X, the root %.4f units from its target, on screen %.5f from where the camera sees the target, %.2f m deep", got, static_cast<double>(miss), static_cast<double>(ndc), static_cast<double>(s.clip[3] / 11.4f));
    const unsigned all = carry::B_W | carry::B_VW | carry::B_PVW;
    return (got & all) == all && s.pvw && miss < 2e-3f && ndc < 2e-3f && s.clip[3] > 2.f && s.clip[3] < 9.f && !tr;
}
static void test_carry() {
    char a[200], w[320];
    for (float sc : { 1.f, 0.01f }) {
        const bool g = carry_at(20.3f, 17.4f, sc, a, sizeof(a));
        snprintf(w, sizeof(w), "carry on the ground (the weapon 17 units up, the model's scale %g): the moved draw is on the grip (%s)", static_cast<double>(sc), a); check(g, w);
        const bool h = carry_at(50.7f, 48.25f, sc, a, sizeof(a));
        snprintf(w, sizeof(w), "carry in the Bushido stance (the weapon 48 units up, the eye 50.7): the same (%s)", a); check(h, w);
    }
    // the camera check
    float Rn[9]; rot_rows(v3(0.1f, 1.f, 0.05f), 2.6f, Rn);
    const float eye[3] = { 26.1f, 50.7f, -11.5f };
    float I[16]; carry::m4_identity(I); for (int r = 0; r < 3; ++r) { for (int c = 0; c < 3; ++c) I[r*4+c] = Rn[c*3+r]; I[r*4+3] = eye[r]; }
    float d[16], off = -1.f, rot = -1.f;
    float TR[9]; rot_rows(v3(0.3f, 0.5f, 0.2f), 0.8f, TR); float To[3] = { 24.f, 47.f, -7.f };
    float TR0[9], To0[3]; std::memcpy(TR0, TR, sizeof(TR)); std::memcpy(To0, To, sizeof(To));
    const bool same = carry::cam_delta(I, eye, Rn, d, &off, &rot);
    check(!same && off == 0.f && rot < 1e-6f && d[0] == 1.f && d[3] == 0.f, "the draw's camera is the published one: no change is asked for (the old path, bit for bit)");
    // the published camera 30.4 units higher than the one the draw is seen through (the picture the owner described)
    const float pub[3] = { 26.1f, 81.1f, -11.5f };
    const bool diff = carry::cam_delta(I, pub, Rn, d, &off, &rot);
    carry::cam_apply(d, TR, To);
    // seen through the draw's camera, the carried target is where the first was seen through the published one
    bool ok = diff && std::fabs(off - 30.4f) < 1e-3f;
    for (int r = 0; r < 3 && ok; ++r) {
        const float a0 = Rn[r*3]*(To0[0] - pub[0]) + Rn[r*3+1]*(To0[1] - pub[1]) + Rn[r*3+2]*(To0[2] - pub[2]);
        const float a1 = Rn[r*3]*(To[0] - eye[0]) + Rn[r*3+1]*(To[1] - eye[1]) + Rn[r*3+2]*(To[2] - eye[2]);
        if (std::fabs(a0 - a1) > 1e-3f) ok = false;
    }
    for (int i = 0; i < 9 && ok; ++i) if (std::fabs(TR[i] - TR0[i]) > 1e-5f) ok = false;   // the same heading: the rotation stays
    check(ok, "a published camera 30.4 units from the draw's: the target is carried over, and is seen in the same place through the draw's camera");
    float Rp[9]; rot_rows(v3(0.1f, 1.f, 0.05f), 2.6f + 0.3f, Rp);
    std::memcpy(TR, TR0, sizeof(TR)); std::memcpy(To, To0, sizeof(To));
    const bool turned = carry::cam_delta(I, eye, Rp, d, &off, &rot); carry::cam_apply(d, TR, To);
    ok = turned && rot > 0.01f;
    for (int r = 0; r < 3 && ok; ++r) {
        const float a0 = Rp[r*3]*(To0[0] - eye[0]) + Rp[r*3+1]*(To0[1] - eye[1]) + Rp[r*3+2]*(To0[2] - eye[2]);
        const float a1 = Rn[r*3]*(To[0] - eye[0]) + Rn[r*3+1]*(To[1] - eye[1]) + Rn[r*3+2]*(To[2] - eye[2]);
        if (std::fabs(a0 - a1) > 1e-3f) ok = false;
    }
    check(ok, "a published camera turned 0.3 rad from the draw's: carried over the same way");
    const float near_eye[3] = { 26.1f + 0.015f, 50.7f, -11.5f };
    check(!carry::cam_delta(I, near_eye, Rn, d) && carry::cam_delta(I, pub, Rn, d), "under 0.02 units and 0.0001 in rotation: the same camera");
    float bad[16]; std::memcpy(bad, I, sizeof(bad)); bad[0] *= 1.5f;
    float nanp[3] = { NAN, 0.f, 0.f };
    check(!carry::cam_delta(bad, pub, Rn, d) && !carry::cam_delta(I, nanp, Rn, d) && !carry::cam_delta(nullptr, pub, Rn, d), "an inverse view that is not a camera's, or a published eye that is not finite: nothing is changed");
}

int main() {
    test_axes();
    test_measured();
    test_line();
    test_rule(2, "Auron's Bushido");
    test_rule(0, "Tidus's Swordplay");
    test_targets();
    test_odv();
    test_carry();
    printf("%d checks, %d failed\n", g_n, g_fail);
    return g_fail ? 1 : 0;
}
