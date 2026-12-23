// SPDX-License-Identifier: MIT

namespace FFXVR;

// cpu-lean (design-notes "Sphere grid frame pacing and CPU timings (4 Nov 2026)"): the render thread's managed time per frame,
// in Stopwatch sections, sent once a frame to native (ffxvr_cpu_report, ABI 38), which prints the window's average and maximum
// on the cpu: line with every perf: line. Stopwatch.GetTimestamp only (QPC); no allocation, nothing logged here. Always on.
// The order of the values is native's cpu_line::M_*.
// grid-timer: two settings ride after the timings (native reads v[M_N], v[M_N + 1]; same export, no ABI change):
//   timer_fix (ini, default 0): the process opts out of Windows' timer-resolution and execution-speed throttling and holds
//     timeBeginPeriod(1) for the session. Off by default (review N2): FFX-60fps' PERF-001 already asks for the same, and
//     without FFX-60fps it would move the game's limiter from its own 5 ms timer to 1 ms. For the A/B with PERF-001=0.
//     1 -> 0 at run time releases our 1 ms request only; the opt-out stays until the game restarts.
//   limiter_probe (ini, default 1): the main loop's frame call and the limiter's Sleep are timed for the cpu: line (two
//     redirects in FFX.exe, checked against its bytes; installed once, never removed; 0 later stops the recording and the
//     game-window sampling).
// vq-lean: a third setting rides after them (native reads v[M_N + 2]; same export):
//   fast_reads (ini, default 1): the render thread's guarded reads keep the memory runs VirtualQuery found readable until
//     the next Present and copy outside FFX.exe's image with ReadProcessMemory (fails instead of faulting); 0: a VirtualQuery
//     before every read, as before. Its numbers (kernel copies, base probes) are on the cpu: line. Native starts with it off;
//     the three settings also go alone (ffxvr_cpu_report(v, -3), review SF1) right after the native loads, before any frame
//     reads, and on every frame whose report is not sent (render_imgui faulted or begin_frame did not run), so the switch
//     never waits on a frame finishing.
// perf-pass: a fourth setting rides after them (native reads v[M_N + 3], or v[3] of the settings alone; same export, no ABI
// change):
//   hitch_ms (ini, default 25, 0..250; Developer > Logging & status): the hitch watch's threshold. A frame whose "xr rest" (the
//     cpu: line's: xr_tick without our xrWaitFrame) is over it, or whose xrWaitFrame is over a display period plus it, gets a
//     hitch: line (at most one a second: the longest step, the GPU at End's return, the GPU split at the game's backbuffer
//     write) and is counted by cause on the cpu: line; a run of them is bracketed by hitch: episode lines. 0 = off (then the
//     GPU phase timers run only with diag_verbose, as before). Always on in the Release logging profile, like perf: and cpu:.
public sealed unsafe partial class FFXVRModule {

    private delegate* unmanaged[Cdecl]<float*, int, void> _fn_cpu_report;   // ABI 38

    private const int k_cpu_n = 15, k_cpu_settings = 4;   // the timings, then timer_fix, limiter_probe, fast_reads and hitch_ms
    private bool _timer_fix = false, _limiter_probe = true;   // ini timer_fix (default 0), limiter_probe (default 1) (grid-timer)
    private bool _fast_reads = true;                          // ini fast_reads (default 1) (vq-lean)
    private int _hitch_ms = 25;                               // ini hitch_ms (default 25 ms, 0 = off) (perf-pass: the hitch watch)
    // the frame's stamps (render thread)
    private long _cpu_t_top, _cpu_t_bf0, _cpu_t_bf1, _cpu_t_win0, _cpu_t_win1, _cpu_t_push0, _cpu_t_push1, _cpu_t_end;
    // accumulated inside push_all (a section can run more than once a frame: body_hide_push has three call sites)
    private long _cpu_player, _cpu_body, _cpu_ride, _cpu_hands, _cpu_tap;
    private int _cpu_gc0 = -1, _cpu_gc1, _cpu_gc2;
    private bool _cpu_done;   // render_imgui_inner reached its end this frame (a fault mid-way sends nothing)

    private static long cpu_now() => System.Diagnostics.Stopwatch.GetTimestamp();
    private static readonly double k_cpu_ms = 1000.0 / System.Diagnostics.Stopwatch.Frequency;
    private static float cpu_ms(long t0, long t1) => t0 != 0 && t1 >= t0 ? (float)((t1 - t0) * k_cpu_ms) : 0f;

    /// <summary>Top of render_imgui: a new frame's stamps.</summary>
    private void cpu_frame_start() {
        _cpu_t_top = cpu_now();
        _cpu_t_bf0 = _cpu_t_bf1 = _cpu_t_win0 = _cpu_t_win1 = _cpu_t_push0 = _cpu_t_push1 = _cpu_t_end = 0;
        _cpu_player = _cpu_body = _cpu_ride = _cpu_hands = _cpu_tap = 0;
        _cpu_done = false;
    }

    /// <summary>vq-lean (review SF1): timer_fix, limiter_probe and fast_reads alone (n = -3: no timings; natives before vq-lean
    /// ignore n &lt;= 0). From init right after load_native, and from cpu_frame_report when the frame's report is not sent.
    /// perf-pass: hitch_ms fourth (n = -4; a native before perf-pass reads the first three).</summary>
    private void cpu_settings_push() {
        if (_fn_cpu_report == null) return;
        float* v = stackalloc float[k_cpu_settings];
        v[0] = _timer_fix ? 1f : 0f; v[1] = _limiter_probe ? 1f : 0f; v[2] = _fast_reads ? 1f : 0f; v[3] = _hitch_ms;
        _fn_cpu_report(v, -k_cpu_settings);
    }

    /// <summary>End of render_imgui (after PopFont): one report, when begin_frame ran and the frame got to its end; else the
    /// settings alone.</summary>
    private void cpu_frame_report() {
        if (_fn_cpu_report == null) return;
        if (!_cpu_done || _cpu_t_bf1 == 0) { cpu_settings_push(); return; }
        long end = cpu_now();
        int g0 = GC.CollectionCount(0), g1 = GC.CollectionCount(1), g2 = GC.CollectionCount(2);
        if (_cpu_gc0 < 0) { _cpu_gc0 = g0; _cpu_gc1 = g1; _cpu_gc2 = g2; }
        float* v = stackalloc float[k_cpu_n + k_cpu_settings];
        v[0] = cpu_ms(_cpu_t_top, _cpu_t_bf0);                                       // before begin_frame
        v[1] = cpu_ms(_cpu_t_bf0, _cpu_t_bf1);                                       // the begin_frame call (native's own sections are on the line too)
        v[2] = cpu_ms(_cpu_t_bf1, _cpu_t_win0 != 0 ? _cpu_t_win0 : _cpu_t_push0 != 0 ? _cpu_t_push0 : _cpu_t_end);   // hotkeys, hover, pick poll, gestures
        v[3] = cpu_ms(_cpu_t_win0, _cpu_t_win1);                                     // draw_window (0 with F8 closed)
        v[4] = cpu_ms(_cpu_t_push0, _cpu_t_push1);                                   // push_all
        v[5] = (float)(_cpu_player * k_cpu_ms);                                      //   push_player (with body_hide_push and ride_probe)
        v[6] = (float)(_cpu_body * k_cpu_ms);                                        //     body_hide_push
        v[7] = (float)(_cpu_ride * k_cpu_ms);                                        //     ride_probe
        v[8] = (float)(_cpu_hands * k_cpu_ms);                                       //   hands2_push (with hands2_tap_game)
        v[9] = (float)(_cpu_tap * k_cpu_ms);                                         //     hands2_tap_game
        v[10] = cpu_ms(_cpu_t_push1 != 0 ? _cpu_t_push1 : _cpu_t_win1 != 0 ? _cpu_t_win1 : _cpu_t_bf1, end);   // after push_all: the settings reload / save, PopFont
        v[11] = cpu_ms(_cpu_t_top, end);                                             // all of render_imgui
        v[12] = g0 - _cpu_gc0; v[13] = g1 - _cpu_gc1; v[14] = g2 - _cpu_gc2;
        _cpu_gc0 = g0; _cpu_gc1 = g1; _cpu_gc2 = g2;
        v[15] = _timer_fix ? 1f : 0f; v[16] = _limiter_probe ? 1f : 0f;   // grid-timer: native acts on a change only
        v[17] = _fast_reads ? 1f : 0f;                                     // vq-lean: applies from the next read
        v[18] = _hitch_ms;                                                 // perf-pass: the hitch watch's threshold (ms, 0 = off)
        _fn_cpu_report(v, k_cpu_n + k_cpu_settings);
    }

    private const string k_hitch_tip = "The hitch watch: a frame whose submit to the headset (xr_tick without the wait for the next frame) takes longer than this gets one hitch: line in ffxvr_diag.log, at most one a second, with the step that took the time (usually xrEndFrame waiting for the GPU), whether the GPU was still busy then, and where the GPU's time went (before or after the game's write of its own picture). The cpu: line counts them by cause, and a run of them (20 in 2 s) is bracketed by hitch: episode lines. Costs about a microsecond a frame; nothing is written in normal play. 0 = off. Default 25 ms.";
    /// <summary>Developer > Logging & status: the two grid-timer settings and fast_reads; their numbers are on the cpu: line.
    /// perf-pass: the hitch watch's threshold (hitch_ms).</summary>
    private void timer_debug_ui() {
        ImGui.Checkbox("1 ms timer, no Windows timer throttling (timer_fix)##tfix", ref _timer_fix); ui_same(ui_w_check("time the game's frame limiter (limiter_probe)##lprobe"));
        ImGui.Checkbox("time the game's frame limiter (limiter_probe)##lprobe", ref _limiter_probe); ui_same(ui_w_check("fast guarded reads (fast_reads)##freads"));
        ImGui.Checkbox("fast guarded reads (fast_reads)##freads", ref _fast_reads);
        ui_same_note("(cpu: line in ffxvr_diag.log)");
        ui_slider_int("hitch_ms", "hitch watch: log frames slower than (hitch_ms)##hitchms", ref _hitch_ms, 0, 250, "%d ms (0 = off)", UiTag.None, k_hitch_tip, 160f);
    }
}
