// SPDX-License-Identifier: MIT
// ffxvr_odsword.h -- the real sword in the overdrive windows (branch od-sword, 13 Dec 2026; the owner: "For both Tidus and Auron we
// should support swinging their own sword", then: "the bottom to tip angle of the sword should follow our current straight line").
// Pure: no Windows, no D3D, no logging, no allocation.
// With weapon hands holding the character's own weapon in the right controller through Tidus's Swordplay or Auron's Bushido
// strike-the-targets window (stage 2b, ffxvr_wpnh.h), the sword you see is the sword that counts:
//   the line   the blade's direction is the straight line the glowing blade of that overdrive uses (unchanged): Tidus's the
//              right hand's aim pose (the pointing ray) when there is one, else the grip's -Z (ffxvr_odvis.h's light blade);
//              Auron's the grip's -Z tilted by od_targets_blade_pitch (ffxvr_odtarget.h blade_of). line_tidus / line_auron give
//              it in the controller's grip frame (rigid in it), Line::along it in the XR space of the poses.
//   force      the drawn sword is turned onto that line for the window: the character's grip matrix (wpnh::grip_matrix, the
//              values the owner tunes) is kept but for the smallest rotation that lays the model's blade axis (k_model) along
//              the line, and the weapon's root moves to its nearest point on the line (its offset along the line and its roll
//              about it are the grip's). It returns where the drawn tip lies along the line: the root's place plus the blade's
//              length (weapon_grip_<name>'s 7th number, cm, the tip's distance from the root; the built-in length when that is
//              under 5 cm). Outside the windows the grip is drawn as tuned.
//   the hits   odt (Auron) and odg (Tidus) measure on that line from the glowing blade's own start (6 / 5 cm) to the drawn tip;
//              swing_s: odg's swing point, k_swing_m (50 cm) out along it, so a wrist flick moves it as an arm swing does and
//              the thresholds do not depend on the blade's length
// The model's blade axis: carry moves the game's own draws, so the mod never sees the weapon's vertices (they are in GPU buffers)
// and the axis cannot be measured from the model. It is the model axis that the game's own hand holds along the fist: the seeds are
// the game's weapon joint in its hand bone (wpnh_chk/seeds.py, the owner's 28 Nov idle bone dumps), and the hand bone's y is the
// knuckle row (two finger roots spread along it), which wpnh's M puts on the grip's Z; so the model direction the seed's rotation
// puts on the grip's -Z (pinky to thumb: where a held blade points) is the blade, snapped to the nearest model axis (a weapon is
// modelled along one of its axes). axis_from_seed computes it; the unit test pins k_model against it: Tidus +y (6 degrees from
// the seed's exact direction), Auron +x (15 degrees). Only the drawn sword's turn depends on it (a wrong axis would show as a
// sword lying across the line; the hits never use it). Yuna, Kimahri, Wakka, Lulu and Rikku have no overdrive window that holds a
// weapon: no sword.
#pragma once
#include <cmath>
#include <cstdio>
#include <cstring>

#include "ffxvr_odgest.h"
#include "ffxvr_odvis.h"   // qrot, norm, finite3
#include "ffxvr_wpnh.h"    // grip_matrix, k_seed

namespace ods {
using odg::V3; using odg::v3; using odg::dot; using odg::cross; using odg::len;

constexpr float k_swing_m = 0.50f;      // m along the line: odg's swing point
constexpr float k_tip_max = 3.f;        // m: the drawn tip's place along the line is clamped to this
constexpr float k_min_blade = 0.20f;    // m: the hit segment is at least this long past its start
constexpr float k_grip_min_cm = 5.f;    // a grip blade value under this: the built-in length
/// Per character: the blade's axis in the weapon model's own frame (unit, one of the six) and the built-in blade length (m, the
/// tip's distance from the root; the grip table's seeds hold the same: 100 and 120 cm). axis 0 0 0: no sword.
struct Model { float axis[3]; float len; const char* name; };
constexpr Model k_model[wpnh::k_chr_n] = {
    { { 0.f, 1.f, 0.f }, 1.00f, "Tidus's sword" },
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
struct Line { V3 o, d = v3(0.f, 0.f, -1.f); bool ok = false; int src = -1; V3 at(float s) const { return o + d * s; } };   // src (Tidus): 1 the aim pose, 0 the grip's -Z
inline V3 qconj_rot(const float* q, V3 v) { const float c[4] = { -q[0], -q[1], -q[2], q[3] }; return odv::qrot(c, v); }
inline bool quat_ok(const float* q) { if (q == nullptr) return false; const float n = q[0] * q[0] + q[1] * q[1] + q[2] * q[2] + q[3] * q[3]; return std::isfinite(n) && n > 0.5f && n < 1.5f; }
/// Tidus's line (the light blade's, ffxvr_odvis.h draw_tidus) in the right controller's GRIP frame: the aim pose's -Z from the aim
/// pose's origin when there is one (rigid against the grip on a controller), else the grip's own -Z from its origin. Review m2: the
/// one rule for the hit (odg's swing point), the drawn sword (force) and the trail (odv's sword_src): aim_ok (the runtime's flag)
/// and a usable aim quaternion and position; src says which (1 the aim, 0 the grip).
inline Line line_tidus(V3 grip_p, const float* grip_q, bool aim_ok, V3 aim_p, const float* aim_q) {
    Line l; l.o = v3(0.f, 0.f, 0.f); l.d = v3(0.f, 0.f, -1.f); l.ok = quat_ok(grip_q) && odv::finite3(grip_p); l.src = l.ok ? 0 : -1;
    if (!l.ok || !aim_ok || !quat_ok(aim_q) || !odv::finite3(aim_p)) return l;
    const V3 o = qconj_rot(grip_q, aim_p - grip_p), d = odv::norm(qconj_rot(grip_q, odv::qrot(aim_q, v3(0.f, 0.f, -1.f))));
    if (!odv::finite3(o) || len(d) < 0.5f) return l;
    l.o = o; l.d = d; l.src = 1; return l;
}
/// A grip-frame line in the XR space of the poses (the grip pose p, q).
inline Line to_xr(const Line& g, V3 p, const float* q) { Line l = g; l.o = p + odv::qrot(q, g.o); l.d = odv::norm(odv::qrot(q, g.d)); l.ok = g.ok && quat_ok(q) && odv::finite3(l.o) && len(l.d) > 0.5f; return l; }
/// Auron's line (the targets' blade, ffxvr_odtarget.h blade_of) in the GRIP frame: the grip's -Z tilted by the pitch (radians, +: up).
inline Line line_auron(float pitch) { Line l; l.o = v3(0.f, 0.f, 0.f); l.d = v3(0.f, std::sin(pitch), -std::cos(pitch)); l.ok = std::isfinite(pitch); return l; }

// -- the drawn sword ------------------------------------------------------------------------------------------------------------
/// F (row-major 3 x 3): the rotation by an (radians) about the unit axis k (Rodrigues).
inline void rodrigues(V3 k, float an, float* F) {
    const float sn = std::sin(an), cs = std::cos(an), t = 1.f - cs;
    F[0] = cs + k.x * k.x * t;       F[1] = k.x * k.y * t - k.z * sn; F[2] = k.x * k.z * t + k.y * sn;
    F[3] = k.y * k.x * t + k.z * sn; F[4] = cs + k.y * k.y * t;       F[5] = k.y * k.z * t - k.x * sn;
    F[6] = k.z * k.x * t - k.y * sn; F[7] = k.z * k.y * t + k.x * sn; F[8] = cs + k.z * k.z * t;
}
/// m: a grip matrix (wpnh::grip_matrix layout: rotation rows m[0..2], m[4..6], m[8..10]; translation m[3], m[7], m[11]; the grip
/// frame, metres) of character chr's weapon. Turns it by the smallest rotation that puts the model's blade axis on l.d (grip frame)
/// and moves its translation to its nearest point on the line (so its offset along the line and its roll are kept). *tip_s: the
/// drawn tip's place along the line (the root's plus the blade's length from grip, clamped to k_tip_max). f (review M1): the turn's
/// share, 0..1 (Turn: its ease in and out): the rotation's angle and the root's move are that share of the whole; *tip_s is the
/// whole turn's either way. False (m unchanged): no sword for chr, the line not usable or anything not finite. (A grip that puts
/// the root far behind the line's start can give *tip_s <= 0: the glue then keeps the glowing blade's reach and says so.)
inline bool force(float* m, int chr, const Line& l, const float* grip, float* tip_s, bool* len_grip = nullptr, float f = 1.f) {
    f = f < 0.f ? 0.f : f > 1.f ? 1.f : f;
    if (!std::isfinite(f)) return false;
    if (!has_sword(chr) || !l.ok || m == nullptr) return false;
    for (int i = 0; i < 12; ++i) if (!std::isfinite(m[i])) return false;
    const V3 w = odv::norm(l.d); if (len(w) < 0.5f || !odv::finite3(l.o)) return false;
    const float* a = k_model[chr].axis;
    const V3 v = odv::norm(v3(m[0] * a[0] + m[1] * a[1] + m[2] * a[2], m[4] * a[0] + m[5] * a[1] + m[6] * a[2], m[8] * a[0] + m[9] * a[1] + m[10] * a[2]));
    if (len(v) < 0.5f) return false;
    // the smallest rotation from v to w (Rodrigues; opposite: a half turn about an axis across v)
    float F[9];
    const V3 x = cross(v, w); const float c = dot(v, w), s = len(x);
    if (s < 1e-6f && c > 0.f) { const float I[9] = { 1, 0, 0, 0, 1, 0, 0, 0, 1 }; std::memcpy(F, I, sizeof(F)); }
    else if (s < 1e-3f && c < 0.f) {
        // near opposite (review N1: the cross product's cancellation tilts its axis there): a half turn about an axis across v (v ->
        // -v exactly), then the small turn from -v to w; with f < 1 that share of the half turn
        const V3 k = odv::norm(std::fabs(v.x) < 0.9f ? cross(v, v3(1.f, 0.f, 0.f)) : cross(v, v3(0.f, 1.f, 0.f)));
        float H[9]; rodrigues(k, 3.14159265f * f, H);
        if (f < 1.f) std::memcpy(F, H, sizeof(F));
        else {
            const V3 v1 = v * -1.f, x2 = cross(v1, w); const float s2 = len(x2);
            float S[9] = { 1, 0, 0, 0, 1, 0, 0, 0, 1 };
            if (s2 > 1e-9f) rodrigues(x2 * (1.f / s2), std::atan2(s2, dot(v1, w)), S);
            for (int r = 0; r < 3; ++r) for (int q = 0; q < 3; ++q) F[r * 3 + q] = S[r * 3] * H[q] + S[r * 3 + 1] * H[3 + q] + S[r * 3 + 2] * H[6 + q];
        }
    }
    else rodrigues(x * (1.f / s), std::atan2(s, c) * f, F);   // the axis across both
    float R[9]; for (int r = 0; r < 3; ++r) for (int q = 0; q < 3; ++q) R[r * 3 + q] = F[r * 3] * m[q] + F[r * 3 + 1] * m[4 + q] + F[r * 3 + 2] * m[8 + q];
    const V3 t0 = v3(m[3], m[7], m[11]); const float sr = dot(t0 - l.o, w); const V3 t1 = t0 + (l.o + w * sr - t0) * f;
    for (int r = 0; r < 3; ++r) for (int q = 0; q < 3; ++q) m[r * 4 + q] = R[r * 3 + q];
    m[3] = t1.x; m[7] = t1.y; m[11] = t1.z;
    bool lg = false; const float L = blade_len(grip, chr, &lg);
    if (len_grip) *len_grip = lg;
    if (tip_s) { const float ts = sr + L; *tip_s = ts > k_tip_max ? k_tip_max : ts; }
    return true;
}
/// The turn's share over a weapon-hands overdrive hold (review M1). The latch (wpnh::Out::latched) ends on the frame the window
/// closes, while the weight (Out::w[0]) blends the sword back to the game's hand over 0.15 s (Tidus) or 0.35 s (Auron): the turn
/// is kept through that hand-back, so the sword leaves the hand on the line instead of jumping to the tuned grip first. In: it
/// eases in over k_ease_s (0.12 s) from the latch's start (the sword is usually fully in the hand by then: no snap onto the line).
/// Out: kept while the weight is above 0, for up to k_hold_s (0.4 s: the longest hand-back with a margin); if the sword is still in
/// the hand after that (the weight came back: he stood on with it), it eases out over k_ease_s, from where it was. A new
/// character, or `sword` false (the setting off, no sword for him), ends it at once.
struct Turn {
    static constexpr double k_ease_s = 0.12, k_hold_s = 0.40;
    bool on = false; int chr = -1; double t_on = 0.0, t_off = -1.0; float f = 0.f, f_off = 0.f;
    void reset() { on = false; t_off = -1.0; f = 0.f; f_off = 0.f; }
    /// latched: the overdrive's hold; on: the setting on and a sword for c; w: the weapon's weight; t: seconds. Returns the share 0..1.
    float step(bool latched, bool sword, float w, int c, double t) {
        if (c != chr) { reset(); chr = c; }
        if (!sword) { reset(); return 0.f; }
        if (!std::isfinite(t)) return f;
        if (latched) {
            if (!on || t_off >= 0.0) t_on = t - static_cast<double>(on ? f : 0.f) * k_ease_s;   // (back in while easing out: from where it is)
            on = true; t_off = -1.0;
            const double u = (t - t_on) / k_ease_s; f = u >= 1.0 ? 1.f : u <= 0.0 ? 0.f : static_cast<float>(u);
            return f;
        }
        if (!on) return f = 0.f;
        if (t_off < 0.0) { t_off = t; f_off = f; }
        if (!(w > 0.f)) { reset(); return 0.f; }                          // back in the game's hand: done
        const double a = t - t_off;
        if (a < k_hold_s) return f = f_off;                                // the hand-back: kept
        const double u = 1.0 - (a - k_hold_s) / k_ease_s;
        f = u <= 0.0 ? 0.f : static_cast<float>(u) * f_off;
        if (f <= 0.f) reset();
        return f;
    }
};
/// The hit segment's end along the line: the drawn tip, at least k_min_blade past the start s0, at most k_tip_max.
inline float hit_end(float s0, float tip_s) { const float e = tip_s > s0 + k_min_blade ? tip_s : s0 + k_min_blade; return e < k_tip_max ? e : k_tip_max; }
/// odg's swing point's place along the line: k_swing_m, within [s0, s1].
inline float swing_s(float s0, float s1) { return k_swing_m < s0 ? s0 : k_swing_m > s1 ? s1 : k_swing_m; }
/// "Tidus's sword: tip 104 cm along the light blade's line (blade 100 cm, the grip's blade value; the model's +y axis turned onto
/// the line)" (the lines' words).
inline int describe(char* out, size_t n, int chr, float tip_s, float blade_m, bool len_grip, const char* line_name) {
    if (n == 0) return 0;
    if (!has_sword(chr)) return snprintf(out, n, "no sword");
    return snprintf(out, n, "%s: tip %.0f cm along %s (blade %.0f cm, %s; the model's %s axis turned onto the line)", k_model[chr].name, static_cast<double>(tip_s * 100.f),
                    line_name ? line_name : "the line", static_cast<double>(blade_m * 100.f), len_grip ? "the grip's blade value" : "the built-in length", axis_name(k_model[chr].axis));
}

}  // namespace ods
