// SPDX-License-Identifier: MIT
// spike_test.cpp -- the spike watch (ffxvr_slow.h slow::Spike, spell-spike, 23 Dec 2026): a short GPU spike in a battle is
// reported once, with its dump and its end; short ones, stalls, frames outside a battle and repeats are not. Pure header: g++
// on Linux, no Windows, no game. Run: tests/odsword/run.sh (step 4).
#include <cstdio>
#include <cstdint>

#include "ffxvr_slow.h"

static int g_fail = 0, g_n = 0;
static void check(bool ok, const char* what) { g_n++; if (!ok) g_fail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }

struct Run {
    slow::Spike s; double now = 0; int cand = 0, dump = 0, end = 0, admitted = 0, last_why = -1;
    uint64_t key = 1; bool guard = false;
    double t_cand = -1, t_dump = -1, t_end = -1;
    /// `n` frames of `fm` ms with span `span` (span < 0: not read), baseline 6 ms learnt unless told otherwise.
    void frames(int n, double fm, double span, bool battle = true, bool excluded = false, bool learnt = true, double base = 6.0) {
        for (int i = 0; i < n; ++i) {
            now += fm;
            slow::SpikeIn in; in.now = now; in.frame_ms = fm; in.span_ok = span >= 0; in.span = span < 0 ? 0 : span;
            in.base = base; in.learnt = learnt; in.battle = battle; in.excluded = excluded; in.running = true;
            const int ev = s.tick(in);
            if (ev & slow::SPK_CAND) { cand++; if (t_cand < 0) t_cand = now; last_why = s.admit(key, now, guard); if (last_why == slow::SPW_OK) admitted++; }
            if (ev & slow::SPK_DUMP) { dump++; t_dump = now; }
            if (ev & slow::SPK_END) { end++; t_end = now; }
        }
    }
    /// A spike with spans swinging 70 / 25 / 90 ms (the guard's run would reset on the 25s), 66 ms frames.
    void spike(double secs) { const int n = static_cast<int>(secs * 1000.0 / 66.0); for (int i = 0; i < n; ++i) frames(1, 66.0, (i % 3 == 1) ? 25.0 : (i % 3 == 0 ? 70.0 : 90.0)); }
};

/// Why the guard missed the spikes (the owner's 23 Dec logs): its run allows 6 non-slow frames in all, so a 20 s spike whose
/// spans swing around the threshold never makes 120 slow frames. The same frames through slow::Guard: no onset.
static void test_guard_misses() {
    slow::Guard g; double now = 0; int onsets = 0;
    slow::Out out[4];
    auto feed = [&](int n, double fm, double span, double end) {
        for (int i = 0; i < n; ++i) {
            now += fm;
            slow::In in; in.now = now; in.frame_ms = fm; in.span_ok = true; in.span = span; in.end = end; in.running = true; in.focused = true;
            in.avail = 0xF;
            const int k = g.tick(in, out, 4);
            for (int j = 0; j < k; ++j) if (out[j].ev == slow::EV_ONSET) onsets++;
        }
    };
    feed(1200, 11.1, 6.0, 0.3);
    check(g.learnt[0] && g.base[0] > 5.0 && g.base[0] < 7.0, "the guard learns a 6 ms baseline from normal frames");
    for (int i = 0; i < 300; ++i) feed(1, 66.0, (i % 3 == 1) ? 25.0 : (i % 3 == 0 ? 70.0 : 90.0), 50.0);
    check(onsets == 0, "a 20 s spike swinging around the threshold: the guard has no onset (its run resets after 6 misses)");
    Run r; r.frames(300, 11.1, 6.0); r.spike(20.0);
    check(r.admitted == 1, "... the spike watch reports the same frames");
}

int main() {
    test_guard_misses();
    {   Run r; r.frames(900, 11.1, 6.0);
        check(r.cand == 0 && r.dump == 0 && r.end == 0, "normal battle frames (11.1 ms, span 6 ms): nothing"); }
    {   Run r; r.frames(300, 11.1, 6.0); r.spike(3.0); r.frames(300, 11.1, 6.0);
        check(r.cand == 1 && r.admitted == 1, "a 3 s spike swinging around the threshold: one candidate, admitted");
        check(r.t_cand > 0 && r.t_cand - 300 * 11.1 >= 1000.0 && r.t_cand - 300 * 11.1 < 1300.0, "... about 1 s into the spike");
        check(r.end == 1 && r.dump == 1, "... one END and one dump (at the end: shorter than 5 s)");
        check(r.t_end - r.t_dump < 1e-9, "... the dump comes with the END");
        check(r.s.hot_len() >= 2500.0 && r.s.hot_len() <= 3100.0, "... its length to the last hot frame is about 3 s");
        check(r.s.span_max >= 90.0 && r.s.hot_span > 0 && r.s.hot_frame == 0, "... span max 90 ms, hot by the span"); }
    {   Run r; r.frames(300, 11.1, 6.0); r.spike(0.6); r.frames(300, 11.1, 6.0);
        check(r.cand == 0 && r.end == 0, "a 0.6 s spike: not reported"); }
    {   Run r; r.frames(300, 11.1, 6.0, false); r.spike(0.0); for (int i = 0; i < 45; ++i) r.frames(1, 66.0, 80.0, false);
        check(r.cand == 0, "outside a battle: nothing"); }
    {   Run r; for (int i = 0; i < 45; ++i) r.frames(1, 66.0, 80.0, true, true);
        check(r.cand == 0, "excluded frames (native: a transition window, slow motion, the eye-2 test): nothing"); }
    {   Run r; for (int i = 0; i < 10; ++i) { r.frames(1, 66.0, 80.0); r.frames(1, 300.0, 80.0); }
        check(r.cand == 0, "load hitches (Present gaps over 250 ms) between hot frames: no run survives"); }
    {   Run r; r.frames(45, 66.0, 40.0, true, false, false);
        check(r.cand == 0, "no learnt baseline: 40 ms spans are not hot (50 ms needed)");
        r.frames(45, 66.0, 60.0, true, false, false);
        check(r.cand == 1 && r.admitted == 1, "no learnt baseline: 60 ms spans are"); }
    {   Run r; r.frames(45, 66.0, -1.0);
        check(r.cand == 1, "spans not read, frames of 66 ms: hot by the frame time");
        check(r.s.hot_frame > 0 && r.s.hot_span == 0, "... counted as frame-time hot"); }
    {   // (review) sparse hot frames (one 35 ms span every 333 ms) keep a run alive for 20 s; the spike after them is still seen
        Run r; r.frames(300, 11.1, 6.0); for (int i = 0; i < 1800; ++i) r.frames(1, 11.1, i % 30 == 0 ? 35.0 : 6.0);
        check(r.cand == 0, "sparse hot frames (one every 333 ms for 20 s): no candidate");
        const double t = r.now; r.spike(10.0);
        check(r.admitted == 1 && r.t_cand - t < 2500.0, "... a 10 s spike right after them: reported within 2.5 s (the run starts again each second)"); }
    {   Run r; r.frames(45, 11.1, 20.0, true, false, true, 12.0);
        check(r.cand == 0, "a baseline of 12 ms: 20 ms spans are below max(3 x 12, 30)"); }
    {   Run r; r.spike(3.0); r.frames(300, 11.1, 6.0); r.spike(3.0); r.frames(300, 11.1, 6.0);
        check(r.admitted == 1 && r.last_why == slow::SPW_GAP && r.end == 1, "a second spike within 15 s: refused (the gap), no second END or dump");
        check(r.s.refused == 1, "... counted as refused"); }
    {   Run r; r.spike(3.0); r.frames(1800, 11.1, 6.0); r.spike(3.0); r.frames(300, 11.1, 6.0);
        check(r.admitted == 1 && r.last_why == slow::SPW_KEY, "the same key 20 s later: refused (once a session)");
        r.key = 2; r.frames(1800, 11.1, 6.0); r.spike(3.0); r.frames(300, 11.1, 6.0);
        check(r.admitted == 2 && r.end == 2, "another key: reported"); }
    {   Run r; for (int k = 0; k < 6; ++k) { r.key = 100 + k; r.spike(3.0); r.frames(1800, 11.1, 6.0); }
        check(r.admitted == 4 && r.last_why == slow::SPW_SESSION, "at most 4 reports a session"); }
    {   Run r; r.key = 0; r.spike(3.0); r.frames(1800, 11.1, 6.0); r.spike(3.0); r.frames(300, 11.1, 6.0);
        check(r.admitted == 2, "key 0 (not known) is never matched: reported again after the gap"); }
    {   Run r; r.guard = true; r.spike(3.0); r.frames(300, 11.1, 6.0);
        check(r.admitted == 0 && r.last_why == slow::SPW_GUARD && r.end == 0, "the guard's own episode under way: refused"); }
    {   Run r; r.spike(9.0); r.frames(300, 11.1, 6.0);
        check(r.dump == 1 && r.end == 1 && r.t_dump < r.t_end - 1000.0, "a 9 s spike: the dump 5 s after the trigger, before the END");
        check(r.t_dump - r.t_cand >= 5000.0 && r.t_dump - r.t_cand < 5100.0, "... 5 s after the trigger"); }
    {   Run r; r.spike(70.0);
        check(r.end == 1 && r.s.ended_long, "a spike over 60 s: ended at 60 s (the guard's business from there)"); }
    {   Run r; r.spike(2.0);
        // the session stops mid-spike
        slow::SpikeIn in; in.now = r.now + 66.0; in.frame_ms = 66.0; in.span_ok = true; in.span = 80.0; in.base = 6.0; in.learnt = true; in.battle = true; in.running = false;
        const int ev = r.s.tick(in);
        check((ev & slow::SPK_END) && (ev & slow::SPK_DUMP), "the headset session stops during a reported spike: END with the dump"); }
    printf("%d checks, %d failed\n", g_n, g_fail);
    return g_fail == 0 ? 0 : 1;
}
