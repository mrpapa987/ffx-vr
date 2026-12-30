// SPDX-License-Identifier: MIT
// ffxvr_s3text.h -- the game's text over the 3D cinema screen, pure logic (cinema-subs, 30 Dec 2026; design-notes "Text on the
// 3D cinema screen"). No Windows types, no logging, no allocation; unit test tests/s3text/s3text_test.cpp.
//
// On the 3D cinema screen (native g_screen3d_now) the game's UI pass used to stay in the picture: subtitles, text boxes, menus
// and the battle UI were the same in both eyes, so they lay on the screen's surface, while the stereo scene around them had
// depth (things popping out in front of the text, the far background behind it). 3D films set subtitles a little in front of
// the nearest thing in the picture. This file decides:
//
//   split   whether the cinema view splits the UI pass off (the game's UI draws into the UI texture, the scene before them
//           becomes both eye images), as the 3D view always did;
//   place   where the text layer goes: the screen's own rectangle, one quad per eye, each shifted along the screen's width so
//           the two eyes see the text with a crossed disparity: it reads as lying in front of the screen, at the distance the
//           pop-out limit lets the nearest of the picture come, and `front` metres nearer still.
#pragma once
#include <cmath>

namespace s3t {

/// stereo_screen_text: where the game's text goes on the 3D cinema screen.
enum Mode { M_SCREEN = 0,     // on the screen, in front of the picture (default): its own layer over the screen
            M_PANEL = 1,      // on the floating panel (the 3D view's head-locked UI panel: ui_distance / width / height / tilt)
            M_PICTURE = 2 };  // in the picture, as before cinema-subs: no UI split, the text on the screen's surface

constexpr float k_front_max = 2.f;     // stereo_screen_text_front: 0..2 m
constexpr float k_front_default = 0.3f;   // the default: on the owner's 8 m screen at 5.2 m (0.1 % pop-out) about 13 mm crossed
constexpr float k_near_min = 0.5f;        // the text no nearer than this (m), unless the pop-out limit itself is nearer (cinema-subs review)

/// The cinema view splits the UI pass off for `mode` (a valid Mode; anything else is M_SCREEN). M_PICTURE never. M_PANEL only
/// while the floating panel is on (panel_on: ui_panel, which the slow-GPU guard turns off too: native's g_ui_enabled): the text
/// otherwise stays in the picture. M_SCREEN needs no panel; only the slow-GPU guard's "UI split off" (slow_ui_off) keeps it in
/// the picture, as it does in the 3D view.
inline bool split(int mode, bool panel_on, bool slow_ui_off) {
    if (mode == M_PICTURE) return false;
    if (mode == M_PANEL) return panel_on;
    return !slow_ui_off;
}

/// The text layer's placement. disparity: the crossed disparity on the screen's surface (m; the left eye's image right of the
/// right eye's); shift: each eye's quad offset along the screen's width (m, half the disparity: + the left eye's, - the right's);
/// z_text: the distance the two eyes converge the text at (m, from the eyes, centred in front of the screen); z_pop: the
/// distance of the nearest the picture may come (the pop-out limit), which the text is never behind.
struct Place { float shift, disparity, z_text, z_pop; };

/// width, dist: the screen's (m; screen_width, screen_distance); max_pop: the pop-out limit (a fraction of the width,
/// stereo_screen_max_pop / 100: auto depth keeps the nearest character's crossed disparity under max_pop x width); front: the
/// text this many metres nearer than that (stereo_screen_text_front, 0..k_front_max); ipd: the eyes' distance (m; outside
/// 50..80 mm: 64 mm, as the background limit takes it). The text never comes nearer than half the pop-out's distance, so its
/// disparity stays under one eye distance plus twice the pop-out's, nor nearer than k_near_min unless the pop-out limit itself
/// is nearer (then the text sits at the limit: a big screen pulled close with a large pop-out put it a few centimetres from the
/// eyes; cinema-subs review). Inputs that are not finite take safe values.
inline Place place(float width, float dist, float max_pop, float front, float ipd) {
    const float W = (std::isfinite(width) && width > 0.1f) ? (width < 100.f ? width : 100.f) : 2.5f;
    const float D = (std::isfinite(dist) && dist > 0.1f) ? (dist < 100.f ? dist : 100.f) : 2.5f;
    const float e = (std::isfinite(ipd) && ipd >= 0.05f && ipd <= 0.08f) ? ipd : 0.064f;
    const float pop = (std::isfinite(max_pop) && max_pop > 0.f) ? (max_pop < 0.2f ? max_pop : 0.2f) : 0.f;
    const float f = (std::isfinite(front) && front > 0.f) ? (front < k_front_max ? front : k_front_max) : 0.f;
    Place o;
    const float dp = pop * W;                       // the pop-out limit as a crossed disparity on the screen (m)
    o.z_pop = D * e / (e + dp);                     // where two eyes e apart, D from the screen, converge that disparity
    const float z = o.z_pop - f;
    const float lo_near = o.z_pop < k_near_min ? o.z_pop : k_near_min;   // comfort: never nearer than 0.5 m, or the limit if that is nearer
    const float lo = 0.5f * o.z_pop > lo_near ? 0.5f * o.z_pop : lo_near;
    o.z_text = z > lo ? z : lo;
    o.disparity = e * (D / o.z_text - 1.f);         // the same relation, the other way (>= dp: never behind the limit)
    if (o.disparity < dp) o.disparity = dp;         // (rounding)
    o.shift = 0.5f * o.disparity;
    return o;
}

} // namespace s3t
