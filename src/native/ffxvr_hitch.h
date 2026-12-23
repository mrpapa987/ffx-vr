// SPDX-License-Identifier: MIT
// ffxvr_hitch.h -- perf-pass (23 Dec 2026): the hitch watch's pure logic (design-notes "The hitch watch, whole-window perf:
// maxima and the first battle's pause"). No Windows, no D3D, no logging: ffxvr_native.cpp feeds it (the block "hitch watch",
// render thread only), tests/hitch/hitch_test.cpp drives it.
//
// What it is for: the owner's hiccups are frames whose "xr rest" (xr_tick without our xrWaitFrame: the copies, the submit,
// xrEndFrame, xrBeginFrame, sync, locate, our own per-frame work) takes 30-190 ms, almost always xrEndFrame waiting for a GPU
// frame that took as long. The cpu: line only has the window's maximum. The watch stamps the frame's steps (QPC, the stage
// names ffxvr_xr.cpp already gives each OpenXR call, and a dozen fixed points in xr_tick) and, for a frame over the threshold,
// keeps one compact event: which step was longest, the GPU at End's return, the game's state, and that frame's GPU span and
// phases when they come back a few Presents later (the rings read without waiting). Nothing is written on the hitch frame:
// at most one `hitch:` line a second goes out later through the log's non-blocking append; the cpu: line counts every hitch
// by cause; a run of hitches (k_ep_start_n in k_ep_window_ms) is bracketed by `hitch: episode` lines.
#pragma once
#include <cstddef>
#include <cstdint>
#include <cstring>

#include "ffxvr_perf.h"   // pgpu::P_N and its phases (the GPU part of an event), pgpu::addf

namespace hitch {

constexpr int k_stamps = 64;              // stamps per frame (xr_tick's ~13 marks + up to ~6 per swapchain over 9 swapchains is ~45)
constexpr int k_top = 3;                  // the longest steps an event keeps
constexpr int k_pending = 8;              // events waiting for their GPU results or for their line
constexpr int k_gpu_wait_frames = 12;     // Presents an event waits for its GPU results (the span ring is 5 late, the phases 3)
constexpr double k_line_gap_ms = 1000.0;  // at most one hitch: line a second
constexpr uint32_t k_lines_max = 300;     // hitch: lines a session (the counts on the cpu: line go on)
constexpr int k_ep_start_n = 20;          // an episode: this many hitches ...
constexpr double k_ep_window_ms = 2000.0; // ... within this long
constexpr int k_ep_end_n = 5;             // it ends when the last k_ep_window_ms hold fewer hitches than this
constexpr int k_ep_ring = 32;             // the recent hitch times kept for that (>= k_ep_start_n)
constexpr double k_period_default_ms = 1000.0 / 90.0;

/// What a hitch frame's longest step was.
enum Cause : int {
    C_END = 0,    // xrEndFrame (the runtime: with a busy GPU, the wait for the frame to finish)
    C_WAIT,       // xrWaitFrame (a wait-only hitch: the wait was over a display period + the threshold)
    C_LOCK,       // taking the game's render lock back after the wait (the load lock release)
    C_IMAGE,      // a swapchain image's acquire or wait
    C_COPY,       // our copy into a swapchain image, or its release
    C_XR,         // another OpenXR call (poll events, xrBeginFrame, xrSyncActions, xrLocateViews)
    C_OURS,       // our own code between the calls (xr_tick's sections, sfast_frame)
    C_LOG,        // ... of which most was writing ffxvr_diag.log
    C_N
};
inline const char* cause_name(int c) {
    static const char* const n[C_N] = { "xrEndFrame", "xrWaitFrame", "lock re-acquire", "swapchain image", "copies", "other OpenXR", "ours", "logging" };
    return c >= 0 && c < C_N ? n[c] : "?";
}
/// Trigger kinds (bits).
enum Kind : int { K_REST = 1, K_WAIT = 2 };
/// Episode events.
enum EpEv : int { EP_NONE = 0, EP_START = 1, EP_END = 2 };

inline bool starts(const char* s, const char* p) { return std::strncmp(s, p, std::strlen(p)) == 0; }
/// The class of a step by the name of the stamp that starts it (ffxvr_xr.cpp's stage() names; an extra frame's "sr: " names
/// are the same calls). Anything that is not an OpenXR call is our own code.
inline int cause_of(const char* s) {
    if (s == nullptr) return C_OURS;
    if (starts(s, "sr: ")) s += 4;
    if (std::strcmp(s, "xrEndFrame") == 0) return C_END;
    if (std::strcmp(s, "xrWaitFrame") == 0) return C_WAIT;
    if (std::strcmp(s, "lock re-acquire") == 0) return C_LOCK;
    if (starts(s, "acquire") || starts(s, "wait image")) return C_IMAGE;
    if (starts(s, "copy") || std::strcmp(s, "release image") == 0) return C_COPY;
    if (std::strcmp(s, "poll events") == 0 || std::strcmp(s, "xrBeginFrame") == 0 || std::strcmp(s, "xrSyncActions") == 0
        || std::strcmp(s, "xrLocateViews") == 0 || std::strcmp(s, "locate") == 0) return C_XR;
    return C_OURS;
}
inline bool is_wait_class(int c) { return c == C_WAIT || c == C_LOCK; }

/// The trigger: xr rest over the threshold, or our xrWaitFrame (with the lock release around it) over one display period plus
/// the threshold (a normal wait is up to one period; VD's half rate doubles the period). thr <= 0: off.
inline int trigger(double rest_ms, double wait_ms, double period_ms, double thr_ms) {
    if (!(thr_ms > 0.0)) return 0;
    const double p = period_ms > 1.0 && period_ms < 100.0 ? period_ms : k_period_default_ms;
    int k = 0;
    if (rest_ms > thr_ms) k |= K_REST;
    if (wait_ms > thr_ms + p) k |= K_WAIT;
    return k;
}

/// One stamp: the QPC time a step started, its name (a string literal: static), its swapchain (-1: none).
struct Stamp { int64_t q; const char* name; int sc; };
/// One frame's stamps, from the start of xr_tick to the end of sfast_frame.
struct Frame {
    Stamp s[k_stamps]; int n = 0; bool over = false;
    void reset() { n = 0; over = false; }
    void mark(int64_t q, const char* name, int sc) {
        if (n < k_stamps) { s[n].q = q; s[n].name = name; s[n].sc = sc; n++; }
        else over = true;
    }
};
/// One step: from a stamp to the next, named by the first.
struct Gap { const char* name = nullptr; int sc = -1; float ms = 0.f; int cause = C_OURS; };

/// The k longest steps of f (k <= k_top), longest first; wait: true = only the wait's steps (xrWaitFrame, lock re-acquire),
/// false = all the others (xr rest). ms_per_tick: 1000 / the QPC frequency. Returns how many.
inline int top_gaps(const Frame& f, double ms_per_tick, bool wait, Gap* out, int k) {
    if (k > k_top) k = k_top;
    int got = 0;
    for (int i = 0; i + 1 < f.n; ++i) {
        const int c = cause_of(f.s[i].name);
        if (is_wait_class(c) != wait) continue;
        const int64_t d = f.s[i + 1].q - f.s[i].q;
        Gap g; g.name = f.s[i].name; g.sc = f.s[i].sc; g.ms = static_cast<float>((d > 0 ? static_cast<double>(d) : 0.0) * ms_per_tick); g.cause = c;
        int at = got;
        while (at > 0 && out[at - 1].ms < g.ms) --at;   // insertion into the sorted top (ties: the earlier step first)
        if (at >= k) continue;
        for (int j = (got < k ? got : k - 1); j > at; --j) out[j] = out[j - 1];
        out[at] = g;
        if (got < k) got++;
    }
    return got;
}
/// Sum of the steps of one cause.
inline double cause_ms(const Frame& f, double ms_per_tick, int cause) {
    double t = 0.0;
    for (int i = 0; i + 1 < f.n; ++i) if (cause_of(f.s[i].name) == cause && f.s[i + 1].q > f.s[i].q) t += static_cast<double>(f.s[i + 1].q - f.s[i].q) * ms_per_tick;
    return t;
}

/// A hitch frame, kept until its line is written.
struct Event {
    uint32_t frame = 0;
    double t = 0.0;                          // the caller's clock (ms) at the hitch
    uint16_t hh = 0, mi = 0, ss = 0, ms = 0; // its local time
    float rest = 0.f, wait = 0.f, period = 0.f, thr = 0.f;
    int kind = 0, cause = C_OURS;
    Gap top[k_top]; int ntop = 0;            // the longest steps of the xr rest
    float wait_frame_ms = 0.f, lock_ms = 0.f;// the wait's two steps
    int gpu_end = -1;                        // the GPU at End's return: -1 unknown, 0 done (the fresh frame's work had finished), 1 still busy
    int waiters = -1;                        // threads waiting for the game's render lock at End's return (-1: not readable)
    int bst = -1, magic = -1;                // battle_state, the magic file in play (-1: none / not a battle)
    uint32_t draws = 0, eye2 = 0;
    int sr = 0; bool fresh = false; uint32_t skipped = 0;   // stick reprojection mode; a fresh base layer; slots the runtime skipped before this frame's begin
    uint32_t diag_n = 0; float diag_ms = 0.f;// ffxvr_diag.log lines written inside the frame's xr_tick, and their time
    bool stamps_over = false;
    // the GPU results, filled later (slot -1: none expected)
    int span_slot = -1; uint32_t span_seq = 0; bool span_done = true, span_ok = false, can_ok = false; float span = 0.f, can = 0.f;
    int ph_slot = -1; uint32_t ph_seq = 0; bool ph_done = true; unsigned ph_mask = 0; float ph[pgpu::P_N] = {};
    int age = 0;                             // Presents since the hitch
    bool complete() const { return (span_done && ph_done) || age >= k_gpu_wait_frames; }
    double severity() const { return rest > wait ? rest : wait; }
};

/// Fills the event's steps and cause from the frame's stamps. diag_ms: the log's time inside the frame.
inline void classify(Event& e, const Frame& f, double ms_per_tick) {
    e.ntop = top_gaps(f, ms_per_tick, false, e.top, k_top);
    e.wait_frame_ms = static_cast<float>(cause_ms(f, ms_per_tick, C_WAIT));
    e.lock_ms = static_cast<float>(cause_ms(f, ms_per_tick, C_LOCK));
    e.stamps_over = f.over;
    if (e.kind & K_REST) {
        e.cause = e.ntop > 0 ? e.top[0].cause : C_OURS;
        if (e.cause == C_OURS && e.ntop > 0 && e.diag_ms >= 0.5f * e.top[0].ms) e.cause = C_LOG;
    }
    else e.cause = e.lock_ms > e.wait_frame_ms ? C_LOCK : C_WAIT;
}

/// The run of hitches that makes an episode (the owner's "it froze for 10-15 s").
struct Episode {
    double t[k_ep_ring] = {}; uint8_t c[k_ep_ring] = {}; float sev[k_ep_ring] = {}; uint32_t fr[k_ep_ring] = {};
    int n = 0, head = 0;                     // the ring: n entries, head = the next write
    bool on = false;
    double t0 = 0.0, t_last = 0.0; uint32_t f0 = 0, f_last = 0;
    uint32_t count = 0, cause[C_N] = {}; float worst = 0.f; double sev_sum = 0.0;
    uint32_t total = 0;                      // episodes this session
    /// Hitches in (now - k_ep_window_ms, now]; *oldest: the ring index of the oldest of them.
    int recent(double now, int* oldest) const {
        int k = 0, o = -1;
        for (int i = 0; i < n; ++i) {
            const int ix = (head - 1 - i + k_ep_ring) % k_ep_ring;
            if (t[ix] > now - k_ep_window_ms) { k++; o = ix; } else break;   // newest first: the first one out of the window ends it
        }
        if (oldest) *oldest = o;
        return k;
    }
    int hitch(double now, int cs, float s, uint32_t frame) {
        t[head] = now; c[head] = static_cast<uint8_t>(cs); sev[head] = s; fr[head] = frame;
        head = (head + 1) % k_ep_ring; if (n < k_ep_ring) n++;
        if (on) {
            count++; if (cs >= 0 && cs < C_N) cause[cs]++; if (s > worst) worst = s; sev_sum += s; t_last = now; f_last = frame;
            return EP_NONE;
        }
        int o = -1; const int k = recent(now, &o);
        if (k < k_ep_start_n || o < 0) return EP_NONE;
        on = true; total++; count = 0; worst = 0.f; sev_sum = 0.0; for (uint32_t& x : cause) x = 0;
        for (int i = 0; i < k; ++i) {
            const int ix = (head - 1 - i + k_ep_ring) % k_ep_ring;
            count++; if (c[ix] < C_N) cause[c[ix]]++; if (sev[ix] > worst) worst = sev[ix]; sev_sum += sev[ix];
        }
        t0 = t[o]; f0 = fr[o]; t_last = now; f_last = frame;
        return EP_START;
    }
    /// Every Present: the episode under way ends when the window holds fewer than k_ep_end_n hitches.
    int tick(double now) {
        if (!on) return EP_NONE;
        if (recent(now, nullptr) >= k_ep_end_n) return EP_NONE;
        on = false;
        return EP_END;
    }
};

/// The cpu: line's counts (since the last cpu: line).
struct WinCounts {
    uint32_t frames = 0, frames_waited = 0;  // Presents with the watch on; of them, someone waited for the render lock at End's return
    uint32_t n = 0, cause[C_N] = {}, end_done = 0, end_busy = 0, end_unk = 0, waited = 0;
    float max = 0.f;
    uint32_t lines = 0, unitemised = 0, episodes = 0;
};

/// The watch: the pending events, the line's rate, the counts, the episode.
struct Watch {
    Event pend[k_pending]; bool used[k_pending] = {};
    double last_line = -1e300; uint32_t lines = 0; bool cap_said = false;
    uint32_t skipped = 0; float skipped_max = 0.f;          // hitches since the last line not itemised (the ring full, or not the worst)
    WinCounts win;
    uint32_t sess_n = 0, sess_cause[C_N] = {}; float sess_max = 0.f;
    Episode ep;

    /// Every Present the watch is on: the frame's lock sample.
    void frame(bool lock_waited) { win.frames++; if (lock_waited) win.frames_waited++; }
    /// A hitch frame (classified): counted, kept for its line. Returns EP_START when it starts an episode.
    int add(const Event& e) {
        const float sev = static_cast<float>(e.severity());
        win.n++; sess_n++;
        if (e.cause >= 0 && e.cause < C_N) { win.cause[e.cause]++; sess_cause[e.cause]++; }
        if (e.gpu_end == 0) win.end_done++; else if (e.gpu_end == 1) win.end_busy++; else win.end_unk++;
        if (e.waiters > 0) win.waited++;
        if (sev > win.max) win.max = sev;
        if (sev > sess_max) sess_max = sev;
        int slot = -1;
        for (int i = 0; i < k_pending; ++i) if (!used[i]) { slot = i; break; }
        if (slot < 0) {   // full: the least severe goes (this one, if it is the least)
            int lo = 0;
            for (int i = 1; i < k_pending; ++i) if (pend[i].severity() < pend[lo].severity()) lo = i;
            if (pend[lo].severity() >= e.severity()) { not_itemised(sev); }
            else { not_itemised(static_cast<float>(pend[lo].severity())); slot = lo; }
        }
        if (slot >= 0) { pend[slot] = e; used[slot] = true; }
        const int r = ep.hitch(e.t, e.cause, sev, e.frame);
        if (r == EP_START) win.episodes++;
        return r;
    }
    void not_itemised(float sev) { skipped++; win.unitemised++; if (sev > skipped_max) skipped_max = sev; }
    /// The span ring's result for slot / seq (ok: the span was read; can_ok: the canary too).
    void gpu_span(int slot, uint32_t seq, bool ok, double ms, bool can_ok, double can_ms) {
        for (int i = 0; i < k_pending; ++i) {
            Event& e = pend[i];
            if (!used[i] || e.span_done || e.span_slot != slot || e.span_seq != seq) continue;
            e.span_done = true; e.span_ok = ok; e.span = static_cast<float>(ms); e.can_ok = can_ok; e.can = static_cast<float>(can_ms);
        }
    }
    /// The phase ring's result for slot / seq (mask 0: not read).
    void gpu_phases(int slot, uint32_t seq, const double v[pgpu::P_N], unsigned mask) {
        for (int i = 0; i < k_pending; ++i) {
            Event& e = pend[i];
            if (!used[i] || e.ph_done || e.ph_slot != slot || e.ph_seq != seq) continue;
            e.ph_done = true; e.ph_mask = mask;
            for (int p = 0; p < pgpu::P_N; ++p) e.ph[p] = (mask & (1u << p)) && v != nullptr ? static_cast<float>(v[p]) : 0.f;
        }
    }
    /// Every Present: the events age; the episode's end. Returns EP_END when the episode under way ended.
    int tick(double now) {
        for (int i = 0; i < k_pending; ++i) if (used[i] && pend[i].age < 1000000) pend[i].age++;
        return ep.tick(now);
    }
    /// The event whose line is due now, or -1: a second since the last line, the line budget left, and a complete event; the
    /// most severe complete one is picked, the other complete ones are dropped (counted as not itemised).
    int due(double now) {
        if (lines >= k_lines_max || now - last_line < k_line_gap_ms) return -1;
        int best = -1;
        for (int i = 0; i < k_pending; ++i) if (used[i] && pend[i].complete() && (best < 0 || pend[i].severity() > pend[best].severity())) best = i;
        if (best < 0) return -1;
        for (int i = 0; i < k_pending; ++i) if (i != best && used[i] && pend[i].complete()) { not_itemised(static_cast<float>(pend[i].severity())); used[i] = false; }
        return best;
    }
    /// The line for pend[i] went out (or was given up): the slot is free, the rate and the "not itemised" count start again.
    void written(int i, double now) {
        if (i >= 0 && i < k_pending) used[i] = false;
        lines++; win.lines++; last_line = now; skipped = 0; skipped_max = 0.f;
    }
    /// The one line that says the budget is spent (true once, when it is).
    bool cap_line_due() { if (lines < k_lines_max || cap_said) return false; cap_said = true; return true; }
    void win_reset() { win = WinCounts{}; }
};

// -- text ------------------------------------------------------------------------------------------------------------------
using pgpu::addf;

inline size_t gap_text(char* b, size_t cap, size_t n, const Gap& g) {
    if (g.sc >= 0) return addf(b, cap, n, "%s (swapchain %d) %.1f", g.name ? g.name : "?", g.sc, static_cast<double>(g.ms));
    return addf(b, cap, n, "%s %.1f", g.name ? g.name : "?", static_cast<double>(g.ms));
}
/// The event's `hitch:` line (without the prefix the log adds). others / others_max: hitches since the last line not itemised.
inline size_t event_text(char* b, size_t cap, const Event& e, uint32_t others, float others_max) {
    if (b == nullptr || cap == 0) return 0;
    b[0] = 0;
    const char* why = (e.kind & K_REST) && (e.kind & K_WAIT) ? "both over" : (e.kind & K_REST) ? "xr rest over" : "xr wait over a period +";
    size_t n = addf(b, cap, 0, "hitch: %02u:%02u:%02u.%03u frame %u: xr rest %.1f ms, xr wait %.1f ms (%s %.0f ms)", e.hh, e.mi, e.ss, e.ms, e.frame,
                    static_cast<double>(e.rest), static_cast<double>(e.wait), why, static_cast<double>(e.thr));
    n = addf(b, cap, n, " | cause %s | longest:", cause_name(e.cause));
    if (e.ntop == 0) n = addf(b, cap, n, " no stamps");
    for (int i = 0; i < e.ntop; ++i) { n = addf(b, cap, n, i ? ", " : " "); n = gap_text(b, cap, n, e.top[i]); }
    if (e.kind & K_WAIT) n = addf(b, cap, n, "; wait: xrWaitFrame %.1f, lock re-acquire %.1f", static_cast<double>(e.wait_frame_ms), static_cast<double>(e.lock_ms));
    if (e.stamps_over) n = addf(b, cap, n, " (stamps full: later steps not split)");
    n = addf(b, cap, n, " | GPU at End's return: %s", e.gpu_end == 0 ? "done" : e.gpu_end == 1 ? "still busy" : "unknown");
    // the frame's GPU span and phases (read later; ms)
    if (!e.span_done && !e.ph_done) n = addf(b, cap, n, " | GPU results not back after %d Presents", e.age);
    else {
        if (e.span_ok) n = addf(b, cap, n, " | GPU span %.1f ms (first clear to Present)", static_cast<double>(e.span));
        else n = addf(b, cap, n, " | GPU span %s", e.span_done ? "not read" : "not back");
        if (e.can_ok) n = addf(b, cap, n, ", canary %.2f", static_cast<double>(e.can));
        const unsigned m = e.ph_mask;
        auto has = [&](int p) { return (m & (1u << p)) != 0; };
        if (!e.ph_done && e.ph_slot >= 0) n = addf(b, cap, n, " | phases not back");
        else if (e.ph_slot < 0) n = addf(b, cap, n, " | phases not timed");
        else if (m == 0) n = addf(b, cap, n, " | phases not ready (skipped, never waited for)");
        else {
            static const char* const nm[pgpu::P_N] = { "pre", "scene", "post", "ui", "ours", "frame", "gap before", "bb" };
            n = addf(b, cap, n, " | phases:");
            for (int p = 0; p < pgpu::P_N; ++p) {
                if (p == pgpu::P_BB || !has(p)) continue;
                n = addf(b, cap, n, " %s %.1f", nm[p], static_cast<double>(e.ph[p]));
            }
            if (has(pgpu::P_BB) && has(pgpu::P_FRAME)) {
                const double to_present = static_cast<double>(e.ph[pgpu::P_FRAME]) - (has(pgpu::P_OURS) ? static_cast<double>(e.ph[pgpu::P_OURS]) : 0.0);
                const double before = to_present - static_cast<double>(e.ph[pgpu::P_BB]);
                n = addf(b, cap, n, "; to the game's first backbuffer write %.1f, from it to Present %.1f", before > 0.0 ? before : 0.0, static_cast<double>(e.ph[pgpu::P_BB]));
            }
            else n = addf(b, cap, n, "; no backbuffer write stamped");
        }
    }
    n = addf(b, cap, n, " | battle_state %d, magic %d, draws %u eye2 %u", e.bst, e.magic, e.draws, e.eye2);
    n = addf(b, cap, n, " | sr %d, %s, slots skipped before this frame %u, period %.1f ms", e.sr, e.fresh ? "fresh" : "not fresh", e.skipped, static_cast<double>(e.period));
    if (e.waiters >= 0) n = addf(b, cap, n, " | render lock waiters at End's return %d", e.waiters);
    else n = addf(b, cap, n, " | render lock not readable");
    n = addf(b, cap, n, " | log lines in it %u (%.1f ms)", e.diag_n, static_cast<double>(e.diag_ms));
    if (others) n = addf(b, cap, n, " | %u more since the last hitch: line, not itemised (worst %.1f ms)", others, static_cast<double>(others_max));
    return n;
}
inline size_t causes_text(char* b, size_t cap, size_t n, const uint32_t c[C_N]) {
    for (int i = 0; i < C_N; ++i) n = addf(b, cap, n, "%s%s %u", i ? ", " : "", cause_name(i), c[i]);
    return n;
}
/// The episode lines.
inline size_t episode_start_text(char* b, size_t cap, const Episode& ep, double thr) {
    if (b == nullptr || cap == 0) return 0;
    b[0] = 0;
    size_t n = addf(b, cap, 0, "hitch: episode %u START: %u hitches over %.0f ms in %.1f s (frames %u-%u), worst %.1f ms; by cause: ", ep.total, ep.count, thr,
                    (ep.t_last - ep.t0) / 1000.0, ep.f0, ep.f_last, static_cast<double>(ep.worst));
    return causes_text(b, cap, n, ep.cause);
}
/// now: the caller's clock when the end was seen (the episode's length runs from its first hitch to its last).
inline size_t episode_end_text(char* b, size_t cap, const Episode& ep, double thr, double now) {
    if (b == nullptr || cap == 0) return 0;
    b[0] = 0;
    const double secs = (ep.t_last - ep.t0) / 1000.0;
    size_t n = addf(b, cap, 0, "hitch: episode %u END: lasted %.1f s (frames %u-%u; the last hitch %.1f s ago), %u hitches over %.0f ms (%.1f a second), avg %.1f, worst %.1f ms; by cause: ",
                    ep.total, secs, ep.f0, ep.f_last, (now - ep.t_last) / 1000.0, ep.count, thr, secs > 0.0 ? ep.count / secs : 0.0, ep.count ? ep.sev_sum / ep.count : 0.0, static_cast<double>(ep.worst));
    return causes_text(b, cap, n, ep.cause);
}
/// The cpu: line's part (it starts with " | ").
inline size_t window_text(char* b, size_t cap, const WinCounts& w, double thr, const Watch& h) {
    if (b == nullptr || cap == 0) return 0;
    b[0] = 0;
    if (!(thr > 0.0)) return addf(b, cap, 0, " | hitch watch off (hitch_ms=0)");
    size_t n = addf(b, cap, 0, " | hitches (xr rest over %.0f ms, or xr wait over a period + %.0f): %u, max %.1f ms; by cause: ", thr, thr, w.n, static_cast<double>(w.max));
    n = causes_text(b, cap, n, w.cause);
    n = addf(b, cap, n, "; GPU at End's return done %u, busy %u, unknown %u; render lock waited on at End's return in %u of them (all frames: %u of %u)",
             w.end_done, w.end_busy, w.end_unk, w.waited, w.frames_waited, w.frames);
    n = addf(b, cap, n, "; hitch: lines %u, not itemised %u; episodes started %u%s | session: %u hitches, max %.1f ms, %u lines",
             w.lines, w.unitemised, w.episodes, h.ep.on ? " (one under way)" : "", h.sess_n, static_cast<double>(h.sess_max), h.lines);
    return n;
}

}  // namespace hitch
