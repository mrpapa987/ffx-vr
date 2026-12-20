// SPDX-License-Identifier: MIT

namespace FFXVR;

// Release prep: the logging profile and the version (docs/release.md section 5; tools/set-logging.ps1).
//
// What a fresh install logs (no settings saved yet: every diag_* key at its code default, all off):
//   ffxvr_diag.log   one file a session in Fahrenheit's logs\<session>\ folder (log_dir.cs; the mod folder if that is not
//                    found; no .prev.log since 0.2.0-alpha.1: each session has its own folder), capped at 4 MB a session
//                    (64 MB while any diagnostic is on; ffxvr_native.cpp diag_open_ex). It opens with the versions and the
//                    diagnostics that are on (log_hello), then only events: the headset session, view-mode changes, errors,
//                    loading holds ("sr: hold"), the perf: line every 30 s, one sr: summary per headset session, settings notes.
//   ffxvr_native.log a fixed-size status snapshot (hook counters), rewritten every 30 s.
//   Fahrenheit's own log for this module: events only (settings, battle follow, map changes).
// diag_verbose=1 adds the periodic lines (the native 10 s summaries ui:, view:, uidepth:, imgui:, sr:; the 1 s cursor art:
// line; the shadow per-map lines; the camera trace ffxvr_trace.log; the legacy markers' 1 s "window:" line and the blitzball
// positions in Fahrenheit's log) and lets Ctrl+F9 write a constant-buffer dump. The other diag_* keys are their own
// features' diagnostics, all default 0. The captures (pick, census, sequence, Measure, bones) stay on their buttons.
//
// The version: ffxvr.csproj's <Version> is the assembly's informational version (and the manifest's); the native DLL
// reports its own from ffxvr_version.h (tools/build-mod.ps1). Both show in the overlay and open ffxvr_diag.log.
public sealed unsafe partial class FFXVRModule {

    private bool _diag_verbose = false;        // ini diag_verbose (default 0; an ini older than rev 2 without the key reads 1: settings_migrate)
    private bool _diag_verbose_read;           // the launch read saw the key (settings_migrate)
    private const int k_log_cap_mb = 4, k_log_cap_verbose_mb = 64;
    private int _log_pushed = -1;              // the (flags, cap) last sent to native, as flags | cap << 2 (flags: 1 diag_verbose, 2 diag_crash_lastwords at launch; -1: not yet)
    private int _log_cap_max;                  // review S2: the highest cap sent this session; never lowered (see log_push)
    private int _diag_on_n;                    // diag_on().Count, refreshed with the F8 header (menu.cs menu_refresh)
    private bool _log_hello_done;
    private string _native_version = "?";
    private double _log_size_at; private long _log_size = -1;   // the Developer tab line's file size, read once a second
    private delegate* unmanaged[Cdecl]<int, int, void> _fn_log_config;   // ABI 26
    private delegate* unmanaged[Cdecl]<byte*> _fn_build_info;             // ABI 26

    private static readonly string s_mod_version = assembly_version(typeof(FFXVRModule).Assembly);
    private static readonly string s_fh_version  = assembly_version(typeof(FhModule).Assembly);

    /// <summary>An assembly's informational version ("0.1.0-alpha.2+&lt;commit&gt;"), the commit cut to 7 characters.</summary>
    private static string assembly_version(System.Reflection.Assembly a) {
        try {
            string v = System.Reflection.CustomAttributeExtensions.GetCustomAttribute<System.Reflection.AssemblyInformationalVersionAttribute>(a)?.InformationalVersion
                       ?? a.GetName().Version?.ToString() ?? "?";
            int plus = v.IndexOf('+');
            if (plus >= 0 && v.Length > plus + 8) v = v[..(plus + 8)];
            return v;
        }
        catch { return "?"; }
    }

    /// <summary>Every diagnostic key that is on (the keys tools/set-logging.ps1 -Profile Release turns off). Builds a list: for
    /// the log lines and the UI only; the per-frame path uses diag_any (cpu-lean).</summary>
    private List<string> diag_on() {
        var on = new List<string>();
        if (_diag_verbose) on.Add("diag_verbose");
        if (_diag7) on.Add("diag_build7");
        if (_diag_load) on.Add("diag_load");
        if (_diag_load_lines) on.Add("diag_load_lines");
        if (_diag_actors) on.Add("diag_actors");
        if (_diag_sphere) on.Add("diag_sphere");
        if (_diag_weapon) on.Add("diag_weapon");
        if (_diag_battle) on.Add("diag_battle");
        if (_diag_cluster_bytes) on.Add("diag_cluster_bytes");
        if (_diag_va_log) on.Add("diag_va_log");
        if (_diag_transition) on.Add("diag_transition");
        if (_diag_load_prof != 0) on.Add(I($"diag_load_prof={_diag_load_prof}"));
        if (_diag_crash_lastwords) on.Add("diag_crash_lastwords");
        return on;
    }

    /// <summary>load_native, right after the ABI check: the native version, and the log settings before ffxvr_init (which
    /// starts the camera trace only with diag_verbose=1).</summary>
    private void log_native_loaded() {
        try { if (_fn_build_info != null) _native_version = Marshal.PtrToStringAnsi((nint)_fn_build_info()) ?? "?"; } catch { _native_version = "?"; }
        log_push();
        var on = diag_on();
        _logger.Info($"FFX VR {s_mod_version}, native {_native_version}; diagnostics on: {(on.Count > 0 ? string.Join(", ", on) : "none")}");
    }

    /// <summary>The session log's cap: 64 MB while any diagnostic is on (they are the big writers), else 4 MB.</summary>
    private int log_cap_mb() => diag_any() ? k_log_cap_verbose_mb : k_log_cap_mb;
    /// <summary>cpu-lean: diag_on().Count > 0 without the list and the interpolated string (log_push runs every frame). The same
    /// keys as diag_on, in the same order: keep the two in step.</summary>
    private bool diag_any() => _diag_verbose || _diag7 || _diag_load || _diag_load_lines || _diag_actors || _diag_sphere || _diag_weapon || _diag_battle || _diag_cluster_bytes || _diag_va_log || _diag_transition
                               || _diag_load_prof != 0 || _diag_crash_lastwords;

    /// <summary>From push_all, every frame: diag_verbose and the cap, sent only when they change. The cap is never lowered during
    /// a session (review S2): native closes a log that is already past a lowered cap until the next start (diag_close), so unticking
    /// Developer after a long verbose session would silence every later line, errors included. The cap is only a size guard.
    /// The first argument's value 2 is diag_crash_lastwords as it was at launch (_nl_at, menu_launch_snapshot): the native
    /// last-words handlers (developer only) are installed by ffxvr_init when it is set, and never otherwise. The first call
    /// (log_native_loaded, in load_native) comes before ffxvr_init. No ABI change: the argument was a 0 / 1 flag.</summary>
    private void log_push() {
        if (_fn_log_config == null) return;
        int cap = Math.Max(log_cap_mb(), _log_cap_max), v = (_diag_verbose ? 1 : 0) | (_nl_at.crash_lw ? 2 : 0), key = v | (cap << 2);
        _log_cap_max = cap;
        if (key == _log_pushed) return;
        _log_pushed = key;
        _fn_log_config(v, cap);
    }

    /// <summary>Once, at the first ready frame: the head of this session's ffxvr_diag.log (after the native build line).</summary>
    private void log_hello() {
        if (_log_hello_done || _fn_diag_line == null) return;
        _log_hello_done = true;
        var on = diag_on();
        d7_log(I($"FFX VR {s_mod_version} | native {_native_version} | Fahrenheit {s_fh_version} | .NET {Environment.Version} | Windows {Environment.OSVersion.Version}"));
        d7_log(I($"settings: {(_ini_loaded_keys == 0 ? "none saved at start (defaults)" : I($"Fahrenheit's global state, {_ini_loaded_keys} keys, rev {_ini_rev_read}"))} | headset_autostart {(_headset_autostart ? 1 : 0)}, start_view {_start_view} | diagnostics on: {(on.Count > 0 ? string.Join(", ", on) : "none")} | log cap {log_cap_mb()} MB"));
    }

    /// <summary>Top of Developer > Logging & status: the versions, which diagnostics are on, diag_verbose (developer mode: the same key
    /// as the header's Developer checkbox, vr-menu-design 2.5), and the log's size.</summary>
    private void log_debug_ui() {
        ui_grey(esc($"FFX VR {s_mod_version} | native {_native_version} | Fahrenheit {s_fh_version}"));
        var on = diag_on();
        if (on.Count > 0) {
            ImGui.PushStyleColor(ImGuiCol.Text, new Vector4(1f, 0.8f, 0.3f, 1f));
            ImGui.TextWrapped(esc(I($"diagnostics: {on.Count} on ({string.Join(", ", on)}). A player's install has them all off: tools\\set-logging.ps1 -Profile Release")));
            ImGui.PopStyleColor(1);
        }
        else ui_grey("diagnostics: all off (the release default; tools\\set-logging.ps1 -Profile Dev turns the developer's set on)");
        ui_check("diag_verbose", "developer mode / verbose log (diag_verbose): the periodic summaries in ffxvr_diag.log, the camera trace, Ctrl+F9 dumps (any diagnostic on: log cap 64 MB instead of 4)", ref _diag_verbose, UiTag.None,
                 "The same switch as the header's Developer checkbox: unticking it hides this tab. The camera trace file starts fresh at the next launch.");
        ui_check("diag_crash_lastwords", "crash last words (diag_crash_lastwords; developers only): our own exception and fatal-error handlers write a crash: line to ffxvr_diag.log", ref _diag_crash_lastwords, UiTag.NextLaunch,
                 "For developers only, off by default and in every player's install. Fahrenheit's own crash logs and dumps (the crash folder next to its bin folder) and its per-session logs folder are the normal way to report a crash; Fahrenheit's guide asks mods not to install exception handlers of their own. On: at the next launch, the managed unhandled / first-chance exception lines and the native DLL's CRT fatal-path handlers (invalid parameter, terminate, abort, pure call).");
        if (_now >= _log_size_at) {
            _log_size_at = _now + 1.0;
            string dir = _log_dir_used.Length > 0 ? _log_dir_used : (_mod_dir.Length > 0 ? _mod_dir : ".");   // (log_dir.cs)
            try { var fi = new FileInfo(Path.Combine(dir, "ffxvr_diag.log")); _log_size = fi.Exists ? fi.Length : -1; } catch { _log_size = -1; }
        }
        ui_grey(_log_size < 0 ? "ffxvr_diag.log: not written yet this session"
                                         : I($"ffxvr_diag.log: {_log_size / 1024} KB this session (cap {Math.Max(log_cap_mb(), _log_cap_max)} MB, never lowered before the next start), in {(_log_dir_used.Length > 0 && _log_dir_used == _log_dir ? "Fahrenheit's " + _log_dir_note : "the mod folder")}"));
    }
}
