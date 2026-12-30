// SPDX-License-Identifier: MIT
// cinema_glue_test.cpp -- the 3D cinema screen's grab glue (cinema-grab): ffxvr_native.cpp's cinema_grab_input, its globals and
// the exports ffxvr_xr_screen_set / ffxvr_cinema_grab_set / ffxvr_cinema_grab_poll, cut out by tests/pad/cut_cinema.py into
// cinema_glue.inc and built here behind stand-ins for Windows, the XR layer and the rest of the native DLL. Drives what the
// headset does over a few hundred frames: the screen comes up, a grip and its stick move it, managed's push of the old values is
// ignored until it has read the end (no snap back), the grab holds the game's pad back, the stick stays out of the copy until
// centred, blitzball and the switch keep it off. Pure: g++ on Linux. Run: tests/odsword/run.sh (step 8).
#include <cmath>
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstring>

#include "ffxvr_pad.h"

#define __declspec(x)
struct LARGE_INTEGER { long long QuadPart; };
static long long g_clock = 0;   // the stand-in QPC: 1 tick = 1 us
static void QueryPerformanceCounter(LARGE_INTEGER* t) { t->QuadPart = g_clock; }
static void QueryPerformanceFrequency(LARGE_INTEGER* f) { f->QuadPart = 1000000; }
struct XrHand { bool active; float stick[2]; bool stick_click; bool primary, secondary; float trigger, squeeze; bool menu; bool grip_valid; float grip_q[4], grip_p[3]; };
struct XrInput { bool ready; XrHand hand[2]; };
struct SphGrip { bool owned = false; };
static LARGE_INTEGER g_qpf = {};
static bool g_vrpad_enabled = true, g_xr_active = true, g_screen3d_now = false, g_bt_frozen = false, g_vmc_owned = false, g_vrpad_suppress = false, g_odg = false;
static SphGrip g_sph_grips[2];
static float g_xr_screen_width = 8.f, g_xr_screen_dist = 5.2f; static int g_xr_screen_mode = 0;
static int g_buzz[2] = { 0, 0 }, g_diag_n = 0; static char g_diag_last[256] = "";
static bool odg_grips_are_gestures() { return g_odg; }
static void xr_haptic(int h, float, float) { if (h == 0 || h == 1) g_buzz[h]++; }
static void diag(const char* fmt, ...) { va_list a; va_start(a, fmt); vsnprintf(g_diag_last, sizeof(g_diag_last), fmt, a); va_end(a); g_diag_n++; }

#include "cinema_glue.inc"

static int g_fail = 0, g_n = 0;
static void check(bool ok, const char* what) { g_n++; if (!ok) g_fail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }

/// The headset at 90 Hz: managed's frame (poll, then push of its own values), then native's vrpad_take with the controllers.
struct Sim {
    XrInput raw = {}; XrInput copy = {};
    float m_width = 8.f, m_dist = 5.2f;   // managed's fields (what it pushes and saves)
    int saved = 0, polls_active = 0;
    Sim() { raw.ready = true; for (auto& h : raw.hand) { h.active = true; h.grip_valid = true; h.grip_q[3] = 1.f; } raw.hand[0].grip_p[0] = -0.2f; raw.hand[1].grip_p[0] = 0.2f; }
    void frame() {
        float wd[2]; const int f = ffxvr_cinema_grab_poll(wd);   // poll_gestures (cinema.cs cinema_grab_poll)
        if (f & 1) polls_active++;
        if (f & 5) { m_width = wd[0]; m_dist = wd[1]; }
        if (f & 4) saved++;
        ffxvr_xr_screen_set(0, m_width, m_dist);                   // push_view_rules
        g_clock += 11111;
        g_vrpad_suppress = false;                                  // (gesture_tick resets it, then keeps the grab's)
        copy = raw; cinema_grab_input(copy);                       // vrpad_take
    }
    void run(int n) { for (int i = 0; i < n; ++i) frame(); }
};

int main() {
    ffxvr_cinema_grab_set(1);
    {   Sim s; s.run(5); s.raw.hand[1].squeeze = 1.f; s.run(10);
        check(!g_cg.active() && g_buzz[1] == 0, "the screen not up: a grip is no grab (the stick and the grip stay the game's)");
        s.raw.hand[1].squeeze = 0.f; s.run(2); g_screen3d_now = true; s.run(2);
        s.raw.hand[1].squeeze = 1.f; s.run(2);
        const bool grabbed = g_cg.active() && g_buzz[1] == 1 && g_vrpad_suppress && g_cg_up;
        s.raw.hand[1].stick[1] = 1.f; s.run(90);
        const bool moved = std::fabs(g_xr_screen_dist - 6.2f) < 0.03f && s.copy.hand[1].stick[1] == 0.f && s.m_dist > 6.1f && s.polls_active > 80;
        s.raw.hand[1].squeeze = 0.f; s.run(1);
        const bool ended = !g_cg.active() && g_cg_unread && s.copy.hand[1].stick[1] == 0.f;   // still pushed: held back until centred
        const float d_end = g_xr_screen_dist;
        s.run(1);
        check(grabbed, "screen up, right grip: a grab, one buzz on that hand, the game's pad held back");
        check(moved, "stick up for a second: the screen 1 m farther, live; the stick never reaches the copy; managed's fields follow");
        check(ended && s.saved == 1 && s.m_dist == d_end && g_xr_screen_dist == d_end && std::strstr(g_diag_last, "6.2") != nullptr,
              "let go: saved once, managed's push of the values it had read never moves the screen back, one diag line");
        s.raw.hand[1].stick[1] = 0.f; s.run(1);
        check(s.copy.hand[1].stick[1] == 0.f && !g_cg.stick_hold[1], "the stick centred: it is the game's again");
        s.raw.hand[1].stick[1] = 0.6f; s.run(1);
        check(s.copy.hand[1].stick[1] == 0.6f && !g_vrpad_suppress, "after the grab: the stick and the pad are the game's");
        s.raw.hand[1].stick[1] = 0.f;
        ffxvr_xr_screen_set(0, 3.f, 2.f);
        check(g_xr_screen_width == 3.f && g_xr_screen_dist == 2.f, "no grab, the end read: managed's sliders apply at once again");
        s.m_width = 3.f; s.m_dist = 2.f;
    }
    {   g_cg = pad::CinemaGrab(); g_cg_unread = false; Sim s; s.m_width = g_xr_screen_width = 4.f; s.m_dist = g_xr_screen_dist = 5.f; g_screen3d_now = true; s.run(3);
        s.raw.hand[0].squeeze = 1.f; s.raw.hand[1].squeeze = 1.f; s.run(2);
        s.raw.hand[0].grip_p[0] = -0.4f; s.raw.hand[1].grip_p[0] = 0.4f; s.run(3);   // 0.4 -> 0.8 m apart
        const bool live = std::fabs(g_xr_screen_width - 8.f) < 1e-3f && std::fabs(s.m_width - 8.f) < 1e-3f && g_cg.resize;
        s.raw.hand[0].squeeze = 0.f; s.run(2);   // (the end is read at the next frame's poll)
        check(live && s.saved == 1 && g_cg.hold[1] && std::fabs(s.m_width - 8.f) < 1e-3f, "both grips: 4 -> 8 m wide live, saved as the left lets go, the right still holds");
        s.raw.hand[1].squeeze = 0.f; s.run(2);
    }
    {   g_cg = pad::CinemaGrab(); Sim s; g_screen3d_now = true; ffxvr_cinema_grab_set(1 | 2); s.run(3); s.raw.hand[1].squeeze = 1.f; s.raw.hand[1].stick[1] = 1.f; s.run(30);
        check(!g_cg.active() && !g_cg_up && s.copy.hand[1].stick[1] == 1.f && !g_vrpad_suppress, "blitzball: no grab, the grips and the stick play the game");
        s.raw.hand[1].squeeze = 0.f; s.raw.hand[1].stick[1] = 0.f; ffxvr_cinema_grab_set(0); s.run(3); s.raw.hand[1].squeeze = 1.f; s.run(5);
        check(!g_cg.active(), "stereo_screen_grab=0: no grab");
        s.raw.hand[1].squeeze = 0.f; ffxvr_cinema_grab_set(1 | 4); s.run(3); s.raw.hand[1].squeeze = 1.f; s.raw.hand[1].stick[1] = 1.f; s.run(5);
        check(!g_cg.active() && s.copy.hand[1].stick[1] == 1.f, "a field menu over the screen: no grab (the grips and the stick are the menu's)");
        s.raw.hand[1].squeeze = 0.f; s.raw.hand[1].stick[1] = 0.f; ffxvr_cinema_grab_set(1); s.run(3);
    }
    {   g_cg = pad::CinemaGrab(); Sim s; g_screen3d_now = true; s.run(3); g_sph_grips[1].owned = true; s.raw.hand[1].squeeze = 1.f; s.run(5);
        const bool sph = !g_cg.active();
        s.raw.hand[1].squeeze = 0.f; g_sph_grips[1].owned = false; s.run(2); g_odg = true; s.raw.hand[1].squeeze = 1.f; s.run(5);
        const bool od = !g_cg.active();
        s.raw.hand[1].squeeze = 0.f; g_odg = false; s.run(2); g_vmc_owned = true; s.raw.hand[0].squeeze = 1.f; s.run(5);
        check(sph && od && !g_cg.active(), "a sphere grab's grip, an overdrive's grips and the menu chord's left grip are never the screen's");
        s.raw.hand[0].squeeze = 0.f; g_vmc_owned = false; s.run(2);
    }
    {   g_cg = pad::CinemaGrab(); g_cg_unread = false; Sim s; s.m_dist = g_xr_screen_dist = 5.f; g_screen3d_now = true; s.run(3); s.raw.hand[1].squeeze = 1.f; s.run(2);
        s.raw.hand[1].stick[1] = -1.f; s.run(45); g_screen3d_now = false; s.run(2);
        check(!g_cg.active() && !g_cg_up && s.saved == 1 && std::fabs(s.m_dist - 4.5f) < 0.03f && s.copy.hand[1].stick[1] == 0.f,
              "the screen goes (a menu, a movie) mid-grab: the grab ends and is saved; the pushed stick stays held back");
        s.raw.hand[1].squeeze = 0.f; s.raw.hand[1].stick[1] = 0.f; s.run(2);
    }
    {   g_cg = pad::CinemaGrab(); Sim s; g_screen3d_now = true; s.run(3); s.raw.hand[1].squeeze = 1.f; s.run(2); s.raw.hand[1].stick[1] = 1.f; s.raw.hand[1].stick_click = true; s.run(3);
        check(!s.copy.hand[1].stick_click, "a stick pushed hard enough to click while it moves the screen: the click is kept from the chords (no view chord)");
        s.raw = Sim().raw; s.run(2);
        g_cg = pad::CinemaGrab(); s.run(2); s.raw.hand[1].squeeze = 1.f; s.run(2); s.raw.hand[1].stick_click = true; s.run(2);
        check(s.copy.hand[1].stick_click, "an unused grab: the right stick click still reaches the chords (the view chord leaves the screen)");
    }
    printf("%d checks, %d failed\n", g_n, g_fail);
    return g_fail ? 1 : 0;
}
