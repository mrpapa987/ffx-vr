// SPDX-License-Identifier: MIT
// hitch_test.cpp -- the hitch watch (ffxvr_hitch.h, perf-pass, 23 Dec 2026): the trigger and its threshold, the longest step's
// pick and its cause, the line's rate (one a second, the worst, the rest counted), the session's line budget, the episode's
// brackets; then the glue itself (ffxvr_native.cpp's block, cut out by tests/hitch/cut_hitch.py into hitch_glue.inc) behind
// stand-ins: a frame whose xrEndFrame takes 50 ms with the GPU done at its return, the span and the phases 5 and 3 Presents
// later, one hitch: line written after them and never on the hitch frame. Pure: g++ on Linux, no Windows, no game.
// Run: tests/odsword/run.sh (step 5).
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>

#include "ffxvr_hitch.h"

static int g_fail = 0, g_n = 0;
static void check(bool ok, const char* what) { g_n++; if (!ok) g_fail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }
static bool has(const char* s, const char* sub) { return std::strstr(s, sub) != nullptr; }

// -- the pure part -----------------------------------------------------------------------------------------------------------

/// perf-pass's marker in ffxvr_perf.h: the game's first backbuffer write (M_BB) and the phase from it to Present (P_BB).
static void test_phases_bb() {
    pgpu::Stamps st; const double f = 1000.0;   // ticks a millisecond = 1
    auto set = [&](int m, uint64_t t) { st.t[m] = t; st.have |= 1u << m; };
    set(pgpu::M_START, 100); set(pgpu::M_SCENE, 101); set(pgpu::M_POST, 104); set(pgpu::M_UI, 108); set(pgpu::M_BB, 110); set(pgpu::M_PRESENT, 156); set(pgpu::M_OURS, 157);
    double v[pgpu::P_N]; bool un = false;
    unsigned m = pgpu::phases(st, f, v, &un);
    check((m & (1u << pgpu::P_BB)) && v[pgpu::P_BB] > 45.9 && v[pgpu::P_BB] < 46.1 && !un, "phases: backbuffer to Present 46 ms");
    check((m & (1u << pgpu::P_UI)) && v[pgpu::P_UI] > 47.9 && (m & (1u << pgpu::P_FRAME)) && v[pgpu::P_FRAME] > 56.9, "phases: the others as before (ui 48, frame 57)");
    set(pgpu::M_BB, 102);   // before the UI pass (the game wrote its backbuffer early): still kept, it is not ordered among them
    m = pgpu::phases(st, f, v, &un);
    check((m & (1u << pgpu::P_BB)) && v[pgpu::P_BB] > 53.9 && !un, "phases: a backbuffer write before the UI pass is kept");
    set(pgpu::M_BB, 160);   // after Present (an overlay draw would be; the glue never stamps those)
    m = pgpu::phases(st, f, v, &un);
    check(!(m & (1u << pgpu::P_BB)) && un && (m & (1u << pgpu::P_FRAME)), "phases: one after Present is dropped (out of order), the frame stays");
}

static void test_trigger() {
    using namespace hitch;
    check(trigger(200.0, 200.0, 11.1, 0.0) == 0, "trigger: hitch_ms 0 is off, whatever the frame");
    check(trigger(24.9, 8.0, 11.1, 25.0) == 0, "trigger: xr rest 24.9 ms under 25: no hitch");
    check(trigger(25.1, 8.0, 11.1, 25.0) == K_REST, "trigger: xr rest 25.1 ms: a hitch (rest)");
    check(trigger(3.0, 30.0, 11.1, 25.0) == 0, "trigger: an xr wait of 30 ms at 90 Hz is under a period + 25: no hitch");
    check(trigger(3.0, 40.0, 11.1, 25.0) == K_WAIT, "trigger: an xr wait of 40 ms at 90 Hz: a hitch (wait)");
    check(trigger(3.0, 40.0, 22.2, 25.0) == 0, "trigger: the same wait at VD's half rate (period 22.2) is normal pacing");
    check(trigger(3.0, 40.0, 0.0, 25.0) == K_WAIT, "trigger: no period known yet: 90 Hz is assumed");
    check(trigger(60.0, 120.0, 11.1, 25.0) == (K_REST | K_WAIT), "trigger: both");
}

static void test_cause_of() {
    using namespace hitch;
    check(cause_of("xrEndFrame") == C_END && cause_of("sr: xrEndFrame") == C_END, "cause_of: xrEndFrame (an extra's name too)");
    check(cause_of("xrWaitFrame") == C_WAIT && cause_of("lock re-acquire") == C_LOCK, "cause_of: the wait's two steps");
    check(cause_of("acquire eye 0") == C_IMAGE && cause_of("wait image") == C_IMAGE && cause_of("wait image eye 1") == C_IMAGE, "cause_of: swapchain acquire / wait");
    check(cause_of("copy eye 1") == C_COPY && cause_of("copy") == C_COPY && cause_of("release image") == C_COPY, "cause_of: copies and the release");
    check(cause_of("poll events") == C_XR && cause_of("xrBeginFrame") == C_XR && cause_of("xrSyncActions") == C_XR && cause_of("xrLocateViews") == C_XR, "cause_of: the other OpenXR calls");
    check(cause_of("tick: uidepth, relief, pin") == C_OURS && cause_of("game") == C_OURS && cause_of("layers, before End") == C_OURS
          && cause_of("after xrEndFrame") == C_OURS && cause_of("sfast_frame") == C_OURS && cause_of(nullptr) == C_OURS, "cause_of: everything else is our code");
}

/// A frame of stamps: names with their step lengths (ms), at 10000 ticks a millisecond; the last stamp ends the last step.
struct F {
    hitch::Frame f; int64_t q = 1000000;
    F& step(const char* name, double ms, int sc = -1) { f.mark(q, name, sc); q += static_cast<int64_t>(ms * 10000.0); return *this; }
    F& end() { f.mark(q, "end", -1); return *this; }
};
constexpr double k_mspt = 1.0 / 10000.0;

static F owner_frame(double end_ms) {   // the owner's usual hitch: xrEndFrame waits for the GPU
    F x;
    x.step("tick: lazy inits (uidepth, hands, copy and panel passes), hands pack", 0.05).step("tick: lowres, cut, bt, dream, turn", 0.1)
     .step("tick: eye sources (ImGui copy, save screen, markers, backbuffer copy)", 0.4).step("tick: uidepth, relief, pin", 0.2)
     .step("poll events", 0.02).step("acquire eye 0", 0.05, 0).step("wait image eye 0", 0.1, 0).step("copy eye 0", 0.3, 0).step("release image", 0.05, 0)
     .step("acquire eye 1", 0.05, 1).step("wait image eye 1", 0.1, 1).step("copy eye 1", 0.3, 1).step("release image", 0.05, 1)
     .step("acquire", 0.04, 3).step("wait image", 1.2, 3).step("copy", 0.2, 3).step("release image", 0.04, 3)
     .step("layers, before End", 0.02).step("xrEndFrame", end_ms).step("after xrEndFrame", 0.01)
     .step("xrWaitFrame", 8.0).step("xrBeginFrame", 0.1).step("xrSyncActions", 0.2).step("xrLocateViews", 0.1).step("game", 0.05)
     .step("tick: after xr_frame (unpin, sr, bt line, poses, motion log)", 0.3).step("sfast_frame", 0.01).end();
    return x;
}

static void test_top_gaps() {
    using namespace hitch;
    F x = owner_frame(48.9);
    Gap g[k_top]; const int n = top_gaps(x.f, k_mspt, false, g, k_top);
    check(n == 3, "top_gaps: three steps kept");
    check(n == 3 && std::strcmp(g[0].name, "xrEndFrame") == 0 && g[0].ms > 48.8f && g[0].ms < 49.0f, "top_gaps: xrEndFrame 48.9 ms first");
    check(n == 3 && std::strcmp(g[1].name, "wait image") == 0 && g[1].sc == 3, "top_gaps: then the UI panel's image wait (swapchain 3)");
    check(n == 3 && g[1].ms >= g[2].ms, "top_gaps: longest first");
    Gap w[k_top]; const int nw = top_gaps(x.f, k_mspt, true, w, k_top);
    check(nw == 1 && std::strcmp(w[0].name, "xrWaitFrame") == 0, "top_gaps: the wait's steps apart (xrWaitFrame not in the rest's top)");
    bool wait_in_rest = false; for (int i = 0; i < n; ++i) if (std::strcmp(g[i].name, "xrWaitFrame") == 0) wait_in_rest = true;
    check(!wait_in_rest, "top_gaps: an 8 ms xrWaitFrame does not crowd the rest's top");
    F t; t.step("a", 2.0).step("b", 5.0).step("c", 5.0).step("d", 1.0).end();
    Gap h[2]; const int nh = top_gaps(t.f, k_mspt, false, h, 2);
    check(nh == 2 && std::strcmp(h[0].name, "b") == 0 && std::strcmp(h[1].name, "c") == 0, "top_gaps: ties keep the earlier step first; k = 2 keeps two");
    F one; one.step("only", 3.0);   // one stamp: no step
    check(top_gaps(one.f, k_mspt, false, h, 2) == 0, "top_gaps: one stamp is no step");
    hitch::Frame full; for (int i = 0; i < k_stamps + 5; ++i) full.mark(i, "s", -1);
    check(full.n == k_stamps && full.over, "Frame: past k_stamps the stamps are dropped and flagged");
}

static hitch::Event ev(double t, double rest, double wait = 8.0, double end_ms = -1.0) {
    hitch::Event e; e.t = t; e.rest = static_cast<float>(rest); e.wait = static_cast<float>(wait); e.thr = 25.f; e.period = 11.1f;
    e.kind = hitch::trigger(rest, wait, 11.1, 25.0);
    F x = owner_frame(end_ms >= 0.0 ? end_ms : rest - 4.0);
    hitch::classify(e, x.f, k_mspt);
    e.frame = static_cast<uint32_t>(t / 11.1);
    return e;
}

static void test_classify() {
    using namespace hitch;
    Event e = ev(0, 52.3, 8.0, 48.9);
    check(e.cause == C_END && e.ntop == 3, "classify: the owner's hitch is xrEndFrame's");
    F lg; lg.step("tick: mode rule, eye-2 test, screen, vpanel, bar, imgui line", 30.0).step("xrEndFrame", 1.0).end();
    Event l; l.kind = K_REST; l.diag_ms = 28.0f; classify(l, lg.f, k_mspt);
    check(l.cause == C_LOG, "classify: our step whose time was mostly the log's: logging");
    Event o; o.kind = K_REST; o.diag_ms = 2.0f; classify(o, lg.f, k_mspt);
    check(o.cause == C_OURS, "classify: the same step with 2 ms of log: ours");
    F wt; wt.step("xrWaitFrame", 12.0).step("lock re-acquire", 80.0).step("xrBeginFrame", 0.1).end();
    Event w; w.kind = K_WAIT; classify(w, wt.f, k_mspt);
    check(w.cause == C_LOCK && w.lock_ms > 79.f && w.wait_frame_ms > 11.f, "classify: a wait-only hitch at a battle exit: the lock re-acquire");
    F wf; wf.step("xrWaitFrame", 115.0).step("xrBeginFrame", 0.1).end();
    Event w2; w2.kind = K_WAIT; classify(w2, wf.f, k_mspt);
    check(w2.cause == C_WAIT, "classify: a 115 ms xrWaitFrame: the wait");
}

static void complete(hitch::Watch& w) {   // every pending event gets its GPU results
    for (int i = 0; i < hitch::k_pending; ++i) if (w.used[i]) { w.pend[i].span_done = true; w.pend[i].ph_done = true; }
}

static void test_rate() {
    using namespace hitch;
    Watch w;
    hitch::Event a = ev(1000.0, 40.0); a.span_slot = 2; a.span_seq = 7; a.span_done = false; a.ph_slot = 1; a.ph_seq = 9; a.ph_done = false;
    w.add(a);
    check(w.due(1000.0) < 0, "rate: an event waits for its GPU results");
    w.gpu_span(2, 6, true, 41.0, true, 0.02);
    check(w.due(1001.0) < 0, "rate: a span of another frame in the same slot is not its result");
    w.gpu_span(2, 7, true, 41.0, true, 0.02);
    check(w.due(1002.0) < 0, "rate: the span alone is not enough while the phases are due");
    double v[pgpu::P_N] = { 0.7, 1.9, 3.6, 2.1, 0.3, 46.0, 0.5, 30.0 };
    w.gpu_phases(1, 9, v, (1u << pgpu::P_N) - 1);
    const int i = w.due(1003.0);
    check(i >= 0 && w.pend[i].span_ok && w.pend[i].span > 40.9f && w.pend[i].ph_mask != 0, "rate: with both, its line is due at once (the first of the session)");
    w.written(i, 1003.0);
    w.add(ev(1100.0, 30.0)); w.add(ev(1200.0, 90.0)); w.add(ev(1300.0, 50.0)); complete(w);
    check(w.due(1500.0) < 0, "rate: within a second of the last line: none");
    const int j = w.due(2003.0);
    check(j >= 0 && w.pend[j].rest > 89.f, "rate: a second later, the worst of the three");
    check(w.skipped == 2 && w.skipped_max > 49.f && w.skipped_max < 51.f, "rate: the other two are counted as not itemised (worst 50 ms)");
    char t[1800]; event_text(t, sizeof(t), w.pend[j], w.skipped, w.skipped_max);
    check(has(t, "2 more since the last hitch: line"), "rate: the line says how many were not itemised");
    w.written(j, 2003.0);
    check(w.skipped == 0 && w.win.lines == 2, "rate: counts start again after a line");
    hitch::Event old = ev(2100.0, 35.0); old.span_slot = 0; old.span_seq = 1; old.span_done = false;   // the span never comes back
    w.add(old);
    for (int k = 0; k < k_gpu_wait_frames - 1; ++k) w.tick(2100.0 + k * 11.1);
    check(w.due(3100.0) < 0, "rate: GPU results not back after 11 Presents: still waiting");
    w.tick(2300.0);
    const int k = w.due(3100.0);
    check(k >= 0, "rate: after 12 Presents the line goes without them");
    if (k >= 0) { event_text(t, sizeof(t), w.pend[k], 0, 0.f); check(has(t, "GPU span not back"), "rate: ... and says so"); }
}

static void test_ring_full() {
    using namespace hitch;
    Watch w;
    for (int i = 0; i < k_pending; ++i) w.add(ev(i * 100.0, 30.0 + i));
    w.add(ev(900.0, 29.0));
    bool kept = false; for (int i = 0; i < k_pending; ++i) if (w.used[i] && w.pend[i].rest < 29.5f) kept = true;
    check(!kept && w.skipped == 1, "ring full: a lesser hitch is not kept (counted)");
    w.add(ev(1000.0, 99.0));
    bool big = false, least = false; for (int i = 0; i < k_pending; ++i) { if (w.used[i] && w.pend[i].rest > 98.f) big = true; if (w.used[i] && w.pend[i].rest < 30.5f) least = true; }
    check(big && !least && w.skipped == 2, "ring full: a worse one takes the least one's place");
    check(w.win.n == 10 && w.sess_n == 10, "ring full: every hitch is counted all the same");
}

static void test_cap() {
    using namespace hitch;
    Watch w; double now = 0.0;
    uint32_t lines = 0;
    for (int k = 0; k < 400; ++k) {
        now += 1000.0;
        w.add(ev(now, 40.0)); complete(w);
        const int i = w.due(now);
        if (i >= 0) { w.written(i, now); lines++; }
    }
    check(lines == k_lines_max, "cap: 300 hitch: lines a session");
    check(w.cap_line_due() && !w.cap_line_due(), "cap: the budget's own line once");
    check(w.sess_n == 400, "cap: the hitches past it are still counted");
}

static void test_episode() {
    using namespace hitch;
    {   Watch w; int starts = 0;
        for (int k = 0; k < 60; ++k) { if (w.add(ev(k * 200.0, 40.0)) == EP_START) starts++; w.tick(k * 200.0); }
        check(starts == 0 && !w.ep.on, "episode: a hitch every 200 ms (10 in 2 s) is no episode"); }
    {   Watch w; int starts = 0, ends = 0; double t_start = -1, t_end = -1; double now = 0.0;
        for (int k = 0; k < 10; ++k) { now += 1000.0; w.add(ev(now, 40.0)); w.tick(now); }   // ordinary play: one a second
        // the owner's 23:26 stretch: 15 s at ~14 fps, every frame 60-80 ms
        for (int k = 0; k < 210; ++k) {
            now += 71.0;
            if (w.add(ev(now, 60.0 + (k % 3) * 10.0)) == EP_START) { starts++; t_start = now; }
            if (w.tick(now) == EP_END) ends++;
        }
        const double last = now;
        check(starts == 1 && t_start > 10000.0 + 19 * 71.0 - 1.0 && t_start < 10000.0 + 21 * 71.0, "episode: started at the 20th hitch within 2 s");
        check(w.ep.on && w.win.episodes == 1, "episode: under way through the stretch");
        char t[800]; episode_start_text(t, sizeof(t), w.ep, 25.0);
        check(has(t, "hitch: episode 1 START") && has(t, "xrEndFrame"), "episode: the START line");
        for (int k = 0; k < 400; ++k) { now += 11.1; if (w.tick(now) == EP_END) { ends++; if (t_end < 0) t_end = now; } }
        check(ends == 1 && t_end > last + 1000.0 && t_end < last + 2000.0, "episode: ended 1-2 s after the last hitch (fewer than 5 in 2 s)");
        const double secs = (w.ep.t_last - w.ep.t0) / 1000.0;
        check(secs > 14.0 && secs < 15.5, "episode: its length runs from its first hitch to its last (about 15 s)");
        check(w.ep.count == 211 && w.ep.worst > 79.f, "episode: the 210 of the stretch and the ordinary one 71 ms before it, worst 80 ms");
        episode_end_text(t, sizeof(t), w.ep, 25.0, t_end);
        printf("      %s\n", t);
        check(has(t, "hitch: episode 1 END: lasted 14.9 s") && has(t, "211 hitches"), "episode: the END line");
        for (int k = 0; k < 25; ++k) { now += 50.0; if (w.add(ev(now, 40.0)) == EP_START) starts++; w.tick(now); }
        check(starts == 2 && w.ep.total == 2, "episode: a second run is a second episode");
    }
}

static void test_text() {
    using namespace hitch;
    Event e = ev(0, 52.3, 8.1, 48.9);
    e.hh = 23; e.mi = 26; e.ss = 4; e.ms = 512; e.frame = 21733; e.gpu_end = 0; e.waiters = 1; e.bst = 1; e.magic = 84; e.draws = 431; e.eye2 = 220;
    e.sr = 1; e.fresh = true; e.diag_n = 2; e.diag_ms = 0.3f;
    e.span_ok = true; e.span = 54.8f; e.can_ok = true; e.can = 0.02f;
    e.ph_slot = 1; e.ph_mask = (1u << pgpu::P_N) - 1;
    const float ph[pgpu::P_N] = { 0.7f, 1.9f, 3.6f, 48.0f, 0.3f, 55.1f, 0.4f, 45.8f };
    for (int p = 0; p < pgpu::P_N; ++p) e.ph[p] = ph[p];
    char t[1800]; const size_t n = event_text(t, sizeof(t), e, 0, 0.f);
    printf("      %s\n", t);
    check(n > 0 && n < sizeof(t) - 1, "text: the event line fits its buffer");
    check(has(t, "hitch: 23:26:04.512 frame 21733: xr rest 52.3 ms") && has(t, "cause xrEndFrame"), "text: time, frame, rest, cause");
    check(has(t, "xrEndFrame 48.9") && has(t, "wait image (swapchain 3) 1.2"), "text: the longest steps, with the swapchain");
    check(has(t, "GPU at End's return: done"), "text: the GPU at End's return");
    check(has(t, "to the game's first backbuffer write 9.0, from it to Present 45.8"), "text: the backbuffer split (55.1 - 0.3 - 45.8 = 9.0)");
    check(has(t, "render lock waiters at End's return 1") && has(t, "magic 84"), "text: the lock, the game's state");
    WinCounts wc; wc.n = 3; wc.cause[C_END] = 2; wc.cause[C_IMAGE] = 1; wc.max = 88.f; wc.frames = 2700; wc.frames_waited = 40;
    Watch h; char c[900]; window_text(c, sizeof(c), wc, 25.0, h);
    printf("      %s\n", c);
    check(has(c, " | hitches (xr rest over 25 ms") && has(c, "xrEndFrame 2") && has(c, "swapchain image 1") && has(c, "all frames: 40 of 2700"), "text: the cpu: line's part");
    window_text(c, sizeof(c), wc, 0.0, h);
    check(std::strcmp(c, " | hitch watch off (hitch_ms=0)") == 0, "text: off");
}

// -- the glue (ffxvr_native.cpp's block, behind stand-ins) ---------------------------------------------------------------------
namespace glue {
typedef long long LONGLONG; typedef long LONG; typedef int BOOL; typedef long HRESULT; typedef unsigned long DWORD;
constexpr HRESULT S_OK = 0, S_FALSE = 1; constexpr BOOL FALSE = 0; constexpr unsigned D3D11_ASYNC_GETDATA_DONOTFLUSH = 1;
struct LARGE_INTEGER { long long QuadPart; };
struct SYSTEMTIME { unsigned short wYear, wMonth, wDayOfWeek, wDay, wHour, wMinute, wSecond, wMilliseconds; };
static long long g_clock = 0;                 // QPC ticks: 10000 a millisecond
static LARGE_INTEGER g_qpf = { 10000000 };
static double g_tick_ms = 100000.0;           // GetTickCount64
static inline LONGLONG cpu_q() { return g_clock; }
static inline double cpu_ms(LONGLONG d) { return static_cast<double>(d) * 1000.0 / static_cast<double>(g_qpf.QuadPart); }
static unsigned long long GetTickCount64() { return static_cast<unsigned long long>(g_tick_ms); }
static void GetLocalTime(SYSTEMTIME* t) { *t = SYSTEMTIME{ 2026, 12, 3, 23, 23, 26, 4, 512 }; }
static DWORD g_render_tid = 7, g_tid = 7;
static DWORD GetCurrentThreadId() { return g_tid; }
struct Query {};
struct Ctx { int busy = 0; int calls = 0; HRESULT GetData(Query*, void* d, unsigned, unsigned) { calls++; *static_cast<BOOL*>(d) = busy ? 0 : 1; return busy ? S_FALSE : S_OK; } };
static Ctx g_ctx_obj; static Ctx* g_ctx = &g_ctx_obj;
static Query g_q; static Query* g_srb_q = &g_q; static bool g_srb_issued = true;
static volatile LONG g_hw_thr_ms = 25;
static bool g_hw_rec = false;
static uint32_t g_hw_diag_n = 0; static LONGLONG g_hw_diag_q = 0;
static uint32_t g_frames = 21733; static volatile LONG g_slow_bst = 1;
struct L3d { int32_t magic = 84; bool battle_live(uint32_t) const { return true; } } g_l3d;
static int g_draw_in_frame = 431; static uint32_t g_eye2_draws = 220; static int g_sr_mode = 1;
constexpr int k_gpuq_ring = 6;
static bool g_gpuq_failed = false; static int g_gpuq_cur = 2; static uint32_t g_gpuq_seq[k_gpuq_ring] = { 0, 0, 41, 0, 0, 0 };
static bool g_ph_live = true; static int g_ph_cur = 1; static uint32_t g_ph_seq[pgpu::k_ring] = { 0, 77, 0, 0 };
static std::string g_log; static int g_writes = 0; static bool g_log_busy = false;
static bool diag_try(const char* text) { if (g_log_busy) return false; g_writes++; g_log += text; g_log += "\n"; printf("      log: %s\n", text); return true; }
static void hw_mark(const char* name);
#include "hitch_glue.inc"
static int g_waiters = 1;
static int ril_waiters_now() { return g_waiters; }
static void adv(double ms) { g_clock += static_cast<long long>(ms * 10000.0); }

/// One Present through the glue: xr_tick's stamps as ffxvr_xr.cpp and xr_tick make them, End taking end_ms.
static void present(double end_ms, double wait_ms = 8.0) {
    const LONGLONG q2 = cpu_q();
    LONGLONG wait = 0;
    hw_begin(q2); adv(0.1);
    hw_mark("tick: lowres, cut, bt, dream, turn"); adv(0.3);
    hw_stage("poll events", -1); adv(0.02);
    hw_stage("acquire eye 0", 0); adv(0.05); hw_stage("wait image eye 0", 0); adv(0.1); hw_stage("copy eye 0", 0); adv(0.3); hw_stage("release image", 0); adv(0.05);
    hw_stage("layers, before End", -1); adv(0.02);
    hw_stage("xrEndFrame", -1); adv(end_ms); hw_after_end(); adv(0.01);
    hw_stage("xrWaitFrame", -1); { const LONGLONG w0 = cpu_q(); adv(wait_ms); wait += cpu_q() - w0; }
    hw_stage("xrBeginFrame", -1); adv(0.1); hw_stage("xrLocateViews", -1); adv(0.1); hw_stage("game", -1); adv(0.05);
    hw_mark("tick: after xr_frame (unpin, sr, bt line, poses, motion log)"); adv(0.3);
    hw_mark("sfast_frame"); adv(0.01);
    hw_end(q2, cpu_q(), wait);
    g_tick_ms += 11.1; g_frames++;
}
/// perf_tick's part: the rings read their oldest slots (the slots given), then hw_tick.
static void perf(int span_slot = -1, bool span_ok = false, double span = 0.0, int ph_slot = -1, unsigned ph_mask = 0, const double* ph = nullptr) {
    if (span_slot >= 0) hw_gpu_span(span_slot, span_ok, span, span_ok, 0.02);
    if (ph_slot >= 0) hw_gpu_phases(ph_slot, ph, ph_mask);
    hw_tick();
}
}  // namespace glue

static void test_glue() {
    using namespace glue;
    present(1.0); perf();
    check(g_hw.win.n == 0 && g_hw.win.frames == 1 && !g_hw_hitch_now, "glue: a normal frame: no hitch, one frame counted");
    present(50.0); perf();
    check(g_hw.win.n == 1 && g_hw.win.cause[hitch::C_END] == 1, "glue: End 50 ms: one hitch, xrEndFrame's");
    check(g_writes == 0, "glue: nothing is written on the hitch frame");
    check(g_hw.win.end_done == 1 && g_hw.win.waited == 1, "glue: the GPU done at End's return, the render lock waited on (sampled in after_end)");
    int at = -1; for (int i = 0; i < hitch::k_pending; ++i) if (g_hw.used[i]) at = i;
    check(at >= 0 && g_hw.pend[at].span_slot == 2 && g_hw.pend[at].span_seq == 41 && g_hw.pend[at].ph_slot == 1 && g_hw.pend[at].ph_seq == 77,
          "glue: the event waits on its span slot (2, frame 41) and phase slot (1, frame 77)");
    present(1.0); perf(); present(1.0); perf();
    double ph[pgpu::P_N] = { 0.7, 1.9, 3.6, 48.0, 0.3, 55.1, 0.4, 45.8 };
    present(1.0); perf(-1, false, 0.0, 1, (1u << pgpu::P_N) - 1, ph);   // the phases come back 3 Presents later
    check(g_writes == 0, "glue: phases back, the span not yet: no line");
    present(1.0); perf(); present(1.0); perf(2, true, 54.8);           // the span 5 Presents later
    check(g_writes == 1 && has(g_log.c_str(), "cause xrEndFrame") && has(g_log.c_str(), "xrEndFrame 50.0") && has(g_log.c_str(), "GPU span 54.8")
          && has(g_log.c_str(), "from it to Present 45.8") && has(g_log.c_str(), "frame 21734"), "glue: one hitch: line with its steps, the span and the backbuffer split");
    // the log busy: the line is kept and written at the next Present
    g_log.clear();
    for (int k = 0; k < 100; ++k) { present(1.0); perf(); }
    present(60.0); perf();
    for (int k = 0; k < 4; ++k) { present(1.0); perf(-1, false, 0.0, 1, (1u << pgpu::P_N) - 1, ph); }
    g_log_busy = true; present(1.0); perf(2, true, 61.0);
    check(g_writes == 1 && g_hw_text_pending, "glue: the log busy: the line is kept");
    g_log_busy = false; present(1.0); perf();
    check(g_writes == 2 && has(g_log.c_str(), "xrEndFrame 60.0"), "glue: ... and written at the next Present");
    // hitch_ms 0: nothing is stamped or counted
    g_hw_thr_ms = 0; const uint32_t fr = g_hw.win.frames, nh = g_hw.win.n;
    present(80.0); perf();
    check(g_hw.win.frames == fr && g_hw.win.n == nh && !g_hw_rec && !g_hw_hitch_now, "glue: hitch_ms=0: an 80 ms End is neither stamped nor counted");
    g_hw_thr_ms = 25;
    char c[900]; hw_line_part(c, sizeof(c));
    check(has(c, "hitches (xr rest over 25 ms") && has(c, ": 2, max 6"), "glue: the cpu: line's part counts both");
    check(g_hw.win.n == 0, "glue: ... and starts a new window");
    check(has(hw_status_text(), "hitches over 25 ms this session: 2"), "glue: the F8 status");
}

int main() {
    test_phases_bb();
    test_trigger();
    test_cause_of();
    test_top_gaps();
    test_classify();
    test_rate();
    test_ring_full();
    test_cap();
    test_episode();
    test_text();
    test_glue();
    printf("%d checks, %d failed\n", g_n, g_fail);
    return g_fail ? 1 : 0;
}
