// SPDX-License-Identifier: MIT
// ffxvr_odsword.h -- the real sword in the overdrive windows (branch od-sword, 13 Dec 2026; this rule: od-sword2, 19 Dec 2026).
// Pure: no Windows, no D3D, no logging, no allocation.
// The owner (13 Dec): "For both Tidus and Auron we should support swinging their own sword". With weapon hands holding the
// character's own weapon in the right controller through Tidus's Swordplay or Auron's Bushido strike-the-targets window (stage 2b,
// ffxvr_wpnh.h), the sword you see is the sword that counts.
// The 19 Dec rule (the owner, in the headset on the 13 Dec build: "the sword angle gets weird once the overdrive bar appears, it
// should continue to be what it was in battle"; for Auron "once overdrive starts it goes back to the laser pointer thingy"):
//   the drawn sword  is NOT touched in a window: the tuned grip (wpnh::grip_matrix of weapon_grip_<name>), exactly as in the rest
//                    of the battle. Nothing is turned, eased or moved when the window opens or closes. (The 13 Dec rule, "the
//                    bottom to tip angle of the sword should follow our current straight line", turned the sword onto the glowing
//                    blade's line for the window: ods::force and ods::Turn did that and are gone.)
//   the line         the hits are measured on the sword as drawn: line_of gives the blade's line in the controller's GRIP frame
//                    (rigid in it): from the weapon's root (the grip's x y z) along the model's blade axis (k_model) as the grip's
//                    rotation places it; to_xr takes it into the XR space of the poses. Its length is the grip's blade value
//                    (weapon_grip_<name>'s 7th number, cm: the tip's distance from the root; the built-in length under 5 cm).
//   the hits         odt (Auron's targets) sweeps that line from 6 cm past the root to the tip; odg (Tidus's swing) measures the
//                    point k_swing_m (60 cm) out along it (swing_s), so a wrist flick moves it as an arm swing does and the
//                    thresholds do not depend on the blade's length. The trails follow the same line.
// The model's blade axis: carry moves the game's own draws, so the mod never sees the weapon's vertices (they are in GPU buffers)
// and the axis cannot be measured from the model. With the 19 Dec rule it gives the hits their direction, so it has to be right.
// It is the axis of the DRAW's world frame (the frame grip_matrix places) that the game's own hand holds along the fist, on the
// thumb's side: +x for both swords. That was measured on ONE model each (Tidus's w006, Auron's w022, the swords equipped in the
// owner's log): another sword of theirs could be authored with another frame, and the "overdrive hold" log line names the model
// id for that reason. Evidence (the owner's 19 Dec log, docs/design-notes.md "The sword as drawn"):
//   - Auron's sword (w022) is drawn in its weapon bone's own frame, and the seed (that bone in the hand bone) puts +x on the
//     grip's -Z, 15 degrees off;
//   - Tidus's sword (w006) is drawn a quarter turn about z from its weapon bone (the draw's x, y, z lie on the bone's +y, -x, +z in
//     every dump): the old seed (c 176) was the bone's, so its "+y" was the bone's. In the draw's frame the same direction is +x,
//     and the seed is c -94 now (ffxvr_wpnh.h k_seed);
//   - with a blade of the seeds' length along +x neither sword's tip goes under the floor in any logged pose of that run; along
//     Tidus's old +y it did in 21 of 43;
//   - the owner's tuned grips put +x of both swords in the controller's own up-forward plane (3 and 4 degrees off it).
// axis_from_seed computes the axis from a seed; the unit test (tests/odsword) pins k_model against it. A wrong axis would now
// show as hits and trails that leave the sword sideways (see the test steps in the design notes). Yuna, Kimahri, Wakka, Lulu and
// Rikku have no overdrive window that holds a weapon: no sword.
#pragma once
#include <cmath>
#include <cstdio>
#include <cstring>

#include "ffxvr_odgest.h"
#include "ffxvr_odvis.h"   // qrot, norm, finite3
#include "ffxvr_wpnh.h"    // grip_matrix, k_seed

namespace ods {
using odg::V3; using odg::v3; using odg::dot; using odg::cross; using odg::len;

constexpr float k_swing_m = 0.60f;      // m along the line from the weapon's root: odg's swing point. (60 cm: the 13 Dec build measured 50 cm out on the pointing ray, whose
                                        // origin lay 9 cm ahead of the root in the owner's log, so 59 cm from the root. The thresholds, twice the hand's, were set for that
                                        // point: at 50 cm from the root a wrist flick would read 10 to 15 % slower.)
constexpr float k_tip_max = 3.f;        // m: the tip's place along the line is clamped to this
constexpr float k_min_blade = 0.20f;    // m: the hit segment is at least this long past its start
constexpr float k_grip_min_cm = 5.f;    // a grip blade value under this: the built-in length
constexpr float k_swing_s0 = 0.05f;     // m: Tidus's line starts this far past the weapon's root (Auron's: the targets' own 6 cm, odt::Geo::s0)
/// Per character: the blade's axis in the frame the weapon's draws use (unit, one of the six) and the built-in blade length (m,
/// the tip's distance from the root; the grip table's seeds hold the same: 100 and 120 cm). axis 0 0 0: no sword.
struct Model { float axis[3]; float len; const char* name; };
constexpr Model k_model[wpnh::k_chr_n] = {
    { { 1.f, 0.f, 0.f }, 1.00f, "Tidus's sword" },
    { { 0.f, 0.f, 0.f }, 0.f,   "" },
    { { 1.f, 0.f, 0.f }, 1.20f, "Auron's sword" },
    { { 0.f, 0.f, 0.f }, 0.f,   "" },
    { { 0.f, 0.f, 0.f }, 0.f,   "" },
    { { 0.f, 0.f, 0.f }, 0.f,   "" },
    { { 0.f, 0.f, 0.f }, 0.f,   "" },
};
inline bool has_sword(int chr) { return chr >= 0 && chr < wpnh::k_chr_n && (k_model[chr].axis[0] != 0.f || k_model[chr].axis[1] != 0.f || k_model[chr].axis[2] != 0.f); }
/// The model axis's name ("+x" ... "-z"; "?" for none).
inline const char* axis_name(const float* a) {
    static const char* const k[6] = { "+x", "-x", "+y", "-y", "+z", "-z" };
    for (int i = 0; i < 3; ++i) if (a[i] != 0.f) return k[2 * i + (a[i] < 0.f ? 1 : 0)];
    return "?";
}
/// The model direction a grip's rotation (wpnh::grip_matrix of g: x y z a b c ...) puts on the grip's -Z, exact (ex) and snapped
/// to the nearest of the six model axes (out). The seeds' blade axis (see the top).
inline void axis_from_seed(const float* g, float* out, float* ex = nullptr) {
    float m[12]; wpnh::grip_matrix(g, m);
    const float d[3] = { -m[8], -m[9], -m[10] };   // R^T (0, 0, -1): minus R's third row
    int best = 0; for (int i = 1; i < 3; ++i) if (std::fabs(d[i]) > std::fabs(d[best])) best = i;
    for (int i = 0; i < 3; ++i) { out[i] = i == best ? (d[i] < 0.f ? -1.f : 1.f) : 0.f; if (ex) ex[i] = d[i]; }
}
/// The blade's length (m): the grip's blade value when it is at least 5 cm (from_grip), else the built-in one.
inline float blade_len(const float* grip, int chr, bool* from_grip = nullptr) {
    const bool g = grip != nullptr && std::isfinite(grip[6]) && grip[6] >= k_grip_min_cm;
    if (from_grip) *from_grip = g;
    return g ? grip[6] * 0.01f : has_sword(chr) ? k_model[chr].len : 0.f;
}

// -- the line ------------------------------------------------------------------------------------------------------------------
/// A straight line: origin o and unit direction d (grip frame or XR space, as said).
struct Line { V3 o, d = v3(0.f, 0.f, -1.f); bool ok = false; V3 at(float s) const { return o + d * s; } };
inline bool quat_ok(const float* q) { if (q == nullptr) return false; const float n = q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]; return std::isfinite(n) && n > 0.5f && n < 1.5f; }
/// The sword as drawn, in the controller's GRIP frame: character chr's weapon with the grip values g (x y z cm, a b c degrees:
/// wpnh::grip_matrix, the very matrix carry draws it with). The line starts at the weapon's root and runs along the model's blade
/// axis as that matrix turns it. Not ok: no sword for chr, or a value that is not finite.
inline Line line_of(const float* g, int chr) {
    Line l;
    if (g == nullptr || !has_sword(chr)) return l;
    for (int i = 0; i < 6; ++i) if (!std::isfinite(g[i])) return l;
    float m[12]; wpnh::grip_matrix(g, m);
    const float* a = k_model[chr].axis;
    const V3 d = odv::norm(v3(m[0] * a[0] + m[1] * a[1] + m[2] * a[2], m[4] * a[0] + m[5] * a[1] + m[6] * a[2], m[8] * a[0] + m[9] * a[1] + m[10] * a[2]));
    const V3 o = v3(m[3], m[7], m[11]);
    if (!odv::finite3(o) || !odv::finite3(d) || len(d) < 0.5f) return l;
    l.o = o; l.d = d; l.ok = true; return l;
}
/// A grip-frame line in the XR space of the poses (the grip pose p, q).
inline Line to_xr(const Line& g, V3 p, const float* q) {
    Line l = g;
    if (!g.ok || !quat_ok(q) || !odv::finite3(p)) { l.ok = false; return l; }
    l.o = p + odv::qrot(q, g.o); l.d = odv::norm(odv::qrot(q, g.d)); l.ok = odv::finite3(l.o) && len(l.d) > 0.5f; return l;
}
/// The hit segment's end along the line: the tip, at least k_min_blade past the start s0, at most k_tip_max.
inline float hit_end(float s0, float tip_s) { const float e = tip_s > s0 + k_min_blade ? tip_s : s0 + k_min_blade; return e < k_tip_max ? e : k_tip_max; }
/// odg's swing point's place along the line: k_swing_m, within [s0, s1].
inline float swing_s(float s0, float s1) { return k_swing_m < s0 ? s0 : k_swing_m > s1 ? s1 : k_swing_m; }
/// The angle (degrees) between two directions (any length); 0 when one has none.
inline float angle_deg(V3 a, V3 b) {
    const float n = len(a) * len(b); if (!(n > 1e-12f)) return 0.f;
    const float c = dot(a, b) / n; return std::acos(c > 1.f ? 1.f : c < -1.f ? -1.f : c) * 57.29578f;
}
/// "Auron's sword as drawn: model +x from (3.5 0.1 0.0) cm along (0.07 -0.60 -0.80), grip frame, 37 deg off its -Z; tip 120 cm
/// (the grip's blade value)" (the lines' words; l: line_of's, blade_m and len_grip: blade_len's).
inline int describe(char* out, size_t n, int chr, const Line& l, float blade_m, bool len_grip) {
    if (n == 0) return 0;
    if (!has_sword(chr) || !l.ok) return snprintf(out, n, "no sword");
    return snprintf(out, n, "%s as drawn: model %s from (%.1f %.1f %.1f) cm along (%.2f %.2f %.2f), grip frame, %.0f deg off its -Z; tip %.0f cm (%s)", k_model[chr].name, axis_name(k_model[chr].axis),
                    static_cast<double>(l.o.x * 100.f), static_cast<double>(l.o.y * 100.f), static_cast<double>(l.o.z * 100.f), static_cast<double>(l.d.x), static_cast<double>(l.d.y), static_cast<double>(l.d.z),
                    static_cast<double>(angle_deg(l.d, v3(0.f, 0.f, -1.f))), static_cast<double>(blade_m * 100.f), len_grip ? "the grip's blade value" : "the built-in length");
}

}  // namespace ods
