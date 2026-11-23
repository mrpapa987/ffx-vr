// SPDX-License-Identifier: MIT
// ffxvr_grabpan.h -- grab-pan (23 Nov 2026): the gain on the "grab the world" pan (ini gest_pan_gain, gest_pan_accel). The owner,
// in the diorama: "in some scenes I feel like I am pulling a giant rope to move across the map". A multiplier on the pan only
// (one hand, and the two hands' midpoint), never on the zoom, the turn or the tilt; the acceleration grows it with the hand's
// speed, so a slow pull stays precise and a quick one covers ground. No Windows, no D3D: ffxvr_native.cpp's gesture_tick feeds
// it, grabpan_chk drives it.
#pragma once
#include <cmath>

namespace gpan {

constexpr float k_gain_min = 1.f, k_gain_max = 6.f;     // gest_pan_gain
constexpr float k_accel_min = 0.f, k_accel_max = 2.f;   // gest_pan_accel
constexpr float k_v0 = 0.25f;      // m/s: below this speed no acceleration
constexpr float k_vspan = 0.75f;   // m/s: full acceleration at k_v0 + k_vspan (1 m/s)
constexpr float k_tau = 0.05f;     // s: the speed's smoothing time constant
constexpr float k_glitch = 0.25f;  // m: a hand (or midpoint) move this large in one frame is a tracking glitch: no pan that frame
constexpr float k_dt_def = 1.f / 60.f, k_dt_max = 0.1f;   // s: a frame time outside (0, k_dt_max] is taken as k_dt_def

inline float clampf(float v, float lo, float hi) { return !(v >= lo) ? lo : v > hi ? hi : v; }   // (NaN -> lo)
inline float gain_of(float g) { return clampf(g, k_gain_min, k_gain_max); }
inline float accel_of(float a) { return clampf(a, k_accel_min, k_accel_max); }
/// The defaults (gain 1, no acceleration) leave the pan exactly as before: 1:1, no speed tracking, no glitch filter.
inline bool is_default(float gain, float accel) { return gain_of(gain) == 1.f && accel_of(accel) == 0.f; }

/// gain_eff = gain * (1 + accel * clamp((speed - k_v0) / k_vspan, 0, 1)^1.5)
inline float gain_eff(float gain, float accel, float speed_mps) {
    const float t = clampf((speed_mps - k_v0) / k_vspan, 0.f, 1.f);
    return gain_of(gain) * (1.f + accel_of(accel) * t * std::sqrt(t));
}

/// One pan's speed (a hand, or the two hands' midpoint), smoothed over ~k_tau, frame-rate independent.
struct Speed {
    float v = 0.f;
    void reset() { v = 0.f; }
};

/// One frame of a pan: d = the hand's (or midpoint's) move this frame (m, its length), dt the frame time (s). Returns the
/// multiplier for this frame's pan (0 = a glitch: no pan this frame, the speed left as it was). With the defaults: 1,
/// always, and nothing is tracked (the old behaviour exactly).
inline float step(Speed& s, float d, float dt, float gain, float accel) {
    if (is_default(gain, accel)) { s.reset(); return 1.f; }
    if (!(d >= 0.f) || d > k_glitch) return 0.f;
    if (!(dt > 0.f) || dt > k_dt_max) dt = k_dt_def;
    const float inst = d / dt;
    s.v += (inst - s.v) * (1.f - std::exp(-dt / k_tau));
    return gain_eff(gain, accel, s.v);
}

}  // namespace gpan
