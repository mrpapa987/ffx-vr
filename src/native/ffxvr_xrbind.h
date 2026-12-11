// SPDX-License-Identifier: MIT
// ffxvr_xrbind.h -- the controller bindings ffxvr_xr.cpp suggests besides the Touch and khr/simple ones (0.1.0-alpha.2,
// GitHub #1: the Steam Frame on SteamVR). Pure data and string tests: no OpenXR header, so the unit test reads it as it is.
//
// SteamVR picks a binding in this order: one for the controller in hand, then khr/generic_controller, then a Touch binding
// remapped to the controller. The remapped Touch binding lost the Frame's left stick and left buttons, so the Frame, the
// Valve Index controller and the generic controller each get their own, made so the Quest layout carries over:
//
//   action (ffxvr_xr.cpp)   Touch (unchanged)        Steam Frame                     Index                   generic
//   thumbstick              L/R thumbstick           L/R thumbstick                  L/R thumbstick          L/R thumbstick
//   thumbstick_click        L/R thumbstick/click     L/R thumbstick/click            L/R thumbstick/click    L/R thumbstick/click
//   primary   (A / X)       R a, L x                 R a, L dpad_down                L/R a                   L/R primary
//   secondary (B / Y)       R b, L y                 R b, L dpad_up                  L/R b                   L/R secondary
//   trigger, squeeze        L/R .../value            L/R .../value                   L/R .../value           L/R .../value
//   menu (Start, the F8     L menu                   L view                          L trackpad/force        (none: the profile
//     chord)                                                                         (a firm press)          has no menu button)
//   grip_pose, aim_pose,    L/R                      L/R                             L/R                     L/R
//     haptic
//   touch sensors (VR hands, tried first, dropped if refused):
//   trigger_touch           L/R trigger/touch        L/R trigger/touch               L/R trigger/touch       -
//   thumb_stick             L/R thumbstick/touch     L/R thumbstick/touch            L/R thumbstick/touch    -
//   thumb_rest              L/R thumbrest/touch      - (no thumbrest)                L/R trackpad/touch      -
//   thumb_face              R a/b, L x/y touch       R a/b, L dpad_down/up touch     L/R a/b touch           -
//
// Never bound: system/click (the runtime's), the Frame's right menu (Touch's right menu is the system button, so the mod
// never had a right menu action), the Frame's right x / y, left dpad_left / dpad_right and bumpers (no action of the mod's
// fits them), the Index's trackpad x / y and squeeze/force.
//
// Paths: the Steam Frame's from Valve's Steamworks documentation (Steam Frame > Input, XR_VALVE_frame_controller_interaction);
// the Index's (core OpenXR 1.0, 6.4) and the generic controller's (XR_KHR_generic_controller, 12.16) from the OpenXR 1.1
// specification. A profile that belongs to an extension is suggested only when the runtime lists that extension (and the
// mod enabled it at xrCreateInstance); one path a runtime refuses fails that whole suggestion, so each profile is its own
// call, and the touch sensors go in a first try that falls back to the set without them.
#pragma once
#include <cstddef>
#include <cstring>

namespace xrb {

enum Act { STICK, STICK_CLICK, PRIMARY, SECONDARY, TRIGGER, SQUEEZE, MENU, GRIP, AIM, HAPTIC,
           TRIG_TOUCH, THUMB_STICK, THUMB_REST, THUMB_FACE, ACT_N };
struct Bind { Act a; const char* p; };
struct Profile {
    const char* path;         // the interaction profile
    const char* ext;          // the instance extension it needs (nullptr: core OpenXR)
    const char* name;         // for the log
    const Bind* core; size_t ncore;
    const Bind* sensors; size_t nsensors;   // the touch sensors (VR hands), suggested with core first
};

constexpr const char* k_frame_ext   = "XR_VALVE_frame_controller_interaction";
constexpr const char* k_generic_ext = "XR_KHR_generic_controller";
constexpr const char* k_touch_path  = "/interaction_profiles/oculus/touch_controller";   // ffxvr_xr.cpp's own tables

static const Bind k_frame_core[] = {
    { STICK, "/user/hand/left/input/thumbstick" },                { STICK, "/user/hand/right/input/thumbstick" },
    { STICK_CLICK, "/user/hand/left/input/thumbstick/click" },    { STICK_CLICK, "/user/hand/right/input/thumbstick/click" },
    { PRIMARY, "/user/hand/left/input/dpad_down/click" },         { PRIMARY, "/user/hand/right/input/a/click" },
    { SECONDARY, "/user/hand/left/input/dpad_up/click" },         { SECONDARY, "/user/hand/right/input/b/click" },
    { TRIGGER, "/user/hand/left/input/trigger/value" },           { TRIGGER, "/user/hand/right/input/trigger/value" },
    { SQUEEZE, "/user/hand/left/input/squeeze/value" },           { SQUEEZE, "/user/hand/right/input/squeeze/value" },
    { MENU, "/user/hand/left/input/view/click" },
    { GRIP, "/user/hand/left/input/grip/pose" },                  { GRIP, "/user/hand/right/input/grip/pose" },
    { AIM, "/user/hand/left/input/aim/pose" },                    { AIM, "/user/hand/right/input/aim/pose" },
    { HAPTIC, "/user/hand/left/output/haptic" },                  { HAPTIC, "/user/hand/right/output/haptic" },
};
static const Bind k_frame_sensors[] = {
    { TRIG_TOUCH, "/user/hand/left/input/trigger/touch" },        { TRIG_TOUCH, "/user/hand/right/input/trigger/touch" },
    { THUMB_STICK, "/user/hand/left/input/thumbstick/touch" },    { THUMB_STICK, "/user/hand/right/input/thumbstick/touch" },
    { THUMB_FACE, "/user/hand/left/input/dpad_down/touch" },      { THUMB_FACE, "/user/hand/left/input/dpad_up/touch" },
    { THUMB_FACE, "/user/hand/right/input/a/touch" },             { THUMB_FACE, "/user/hand/right/input/b/touch" },
};
static const Bind k_index_core[] = {
    { STICK, "/user/hand/left/input/thumbstick" },                { STICK, "/user/hand/right/input/thumbstick" },
    { STICK_CLICK, "/user/hand/left/input/thumbstick/click" },    { STICK_CLICK, "/user/hand/right/input/thumbstick/click" },
    { PRIMARY, "/user/hand/left/input/a/click" },                 { PRIMARY, "/user/hand/right/input/a/click" },
    { SECONDARY, "/user/hand/left/input/b/click" },               { SECONDARY, "/user/hand/right/input/b/click" },
    { TRIGGER, "/user/hand/left/input/trigger/value" },           { TRIGGER, "/user/hand/right/input/trigger/value" },
    { SQUEEZE, "/user/hand/left/input/squeeze/value" },           { SQUEEZE, "/user/hand/right/input/squeeze/value" },
    { MENU, "/user/hand/left/input/trackpad/force" },             // no menu button: a firm press of the left trackpad (the runtime thresholds it)
    { GRIP, "/user/hand/left/input/grip/pose" },                  { GRIP, "/user/hand/right/input/grip/pose" },
    { AIM, "/user/hand/left/input/aim/pose" },                    { AIM, "/user/hand/right/input/aim/pose" },
    { HAPTIC, "/user/hand/left/output/haptic" },                  { HAPTIC, "/user/hand/right/output/haptic" },
};
static const Bind k_index_sensors[] = {
    { TRIG_TOUCH, "/user/hand/left/input/trigger/touch" },        { TRIG_TOUCH, "/user/hand/right/input/trigger/touch" },
    { THUMB_STICK, "/user/hand/left/input/thumbstick/touch" },    { THUMB_STICK, "/user/hand/right/input/thumbstick/touch" },
    { THUMB_REST, "/user/hand/left/input/trackpad/touch" },       { THUMB_REST, "/user/hand/right/input/trackpad/touch" },
    { THUMB_FACE, "/user/hand/left/input/a/touch" },              { THUMB_FACE, "/user/hand/left/input/b/touch" },
    { THUMB_FACE, "/user/hand/right/input/a/touch" },             { THUMB_FACE, "/user/hand/right/input/b/touch" },
};
static const Bind k_generic_core[] = {
    { STICK, "/user/hand/left/input/thumbstick" },                { STICK, "/user/hand/right/input/thumbstick" },
    { STICK_CLICK, "/user/hand/left/input/thumbstick/click" },    { STICK_CLICK, "/user/hand/right/input/thumbstick/click" },
    { PRIMARY, "/user/hand/left/input/primary/click" },           { PRIMARY, "/user/hand/right/input/primary/click" },
    { SECONDARY, "/user/hand/left/input/secondary/click" },       { SECONDARY, "/user/hand/right/input/secondary/click" },
    { TRIGGER, "/user/hand/left/input/trigger/value" },           { TRIGGER, "/user/hand/right/input/trigger/value" },
    { SQUEEZE, "/user/hand/left/input/squeeze/value" },           { SQUEEZE, "/user/hand/right/input/squeeze/value" },
    { GRIP, "/user/hand/left/input/grip/pose" },                  { GRIP, "/user/hand/right/input/grip/pose" },
    { AIM, "/user/hand/left/input/aim/pose" },                    { AIM, "/user/hand/right/input/aim/pose" },
    { HAPTIC, "/user/hand/left/output/haptic" },                  { HAPTIC, "/user/hand/right/output/haptic" },
};

#define XRB_N(a) (sizeof(a) / sizeof((a)[0]))
/// The profiles ffxvr_xr.cpp suggests after the Touch and khr/simple ones, in this order.
static const Profile k_profiles[] = {
    { "/interaction_profiles/valve/frame_controller_valve", k_frame_ext, "Steam Frame",
      k_frame_core, XRB_N(k_frame_core), k_frame_sensors, XRB_N(k_frame_sensors) },
    { "/interaction_profiles/valve/index_controller", nullptr, "Valve Index",
      k_index_core, XRB_N(k_index_core), k_index_sensors, XRB_N(k_index_sensors) },
    { "/interaction_profiles/khr/generic_controller", k_generic_ext, "generic controller",
      k_generic_core, XRB_N(k_generic_core), nullptr, 0 },
};
constexpr size_t k_nprofiles = XRB_N(k_profiles);
#undef XRB_N

/// The instance extension name to enable for a name the runtime lists (one of the profiles' extensions), else nullptr. The
/// pointer is the table's own string, so it outlives the runtime's list.
inline const char* profile_ext(const char* listed) {
    if (listed == nullptr) return nullptr;
    for (size_t i = 0; i < k_nprofiles; ++i)
        if (k_profiles[i].ext && std::strcmp(listed, k_profiles[i].ext) == 0) return k_profiles[i].ext;
    return nullptr;
}
/// The extension `ext` is among the n enabled names.
inline bool ext_enabled(const char* const* names, size_t n, const char* ext) {
    for (size_t i = 0; i < n; ++i) if (names[i] && std::strcmp(names[i], ext) == 0) return true;
    return false;
}
/// The index of the profile with this path in k_profiles, or -1.
inline int profile_index(const char* path) {
    if (path == nullptr) return -1;
    for (size_t i = 0; i < k_nprofiles; ++i) if (std::strcmp(path, k_profiles[i].path) == 0) return static_cast<int>(i);
    return -1;
}
/// Whether the touch sensors are bound for the profile the runtime reports (VR hands' g_hs.touch): the Touch profile's own
/// result for Touch; a profile of k_profiles' with its result (sensors[k]); false for any other profile (khr/simple); and
/// the Touch result while the runtime has reported none yet (the behaviour before 0.1.0-alpha.2, so Quest is unchanged).
/// prof: the right hand's profile when it names one ("/..."), else the left's.
inline bool touch_for(const char* right, const char* left, bool touch_bound, const bool* sensors) {
    const char* p = (right && right[0] == '/') ? right : ((left && left[0] == '/') ? left : nullptr);
    if (p == nullptr) return touch_bound;
    if (std::strcmp(p, k_touch_path) == 0) return touch_bound;
    const int k = profile_index(p);
    if (k >= 0) return sensors != nullptr && sensors[k];
    return false;
}

} // namespace xrb
