// SPDX-License-Identifier: MIT

namespace FFXVR;

// fh-compliance C (0.2.0-alpha.1): FFX VR's own logs go into Fahrenheit's per-session logs folder.
//
// What Fahrenheit 1.0.0 does (its docs/design/install-structure.md, "logs"; its src/core/paths.cs, log.cs, module.cs):
//   - every game session gets one folder, <fahrenheit>\logs\<yyyyMMdd_HHmmss>\, named after the time (UTC) at which the
//     framework started; it holds one log per module, named after the module's full type name, and the framework's own
//     logs (core.log). A bug report is that folder, zipped.
//   - our module's log is that folder's FFXVR.FFXVRModule.log: FhModule's constructor opens (and so creates) it, so it is
//     there before init runs.
//   - the folder's path itself is not public API (FhFinder.Logs is internal), so a module has to find it.
// How we find it: from the mod folder (FhModContext.Paths.ModDir, <fahrenheit>\mods\ffxvr), up two levels, then logs\;
// the newest folder whose name is such a time and that holds our module's log (the mod manager and the launcher make
// session folders of their own, without it); and its time must not be before this process started (a folder of an older
// session is never taken). Not found: "" and a note, and the native DLL writes into the mod folder as before (its log's
// first line says so). The search runs once, at init, before the native DLL is loaded.
//
// The native DLL is told with ffxvr_log_dir (ABI 80), the first call after the ABI check (load_native), before any export
// that writes a line; it then writes ffxvr_diag.log, ffxvr_native.log, ffxvr_trace.log, ffxvr_stacks.log, the frame census
// logs and the ffxvr_cbdump_NN.txt dumps there. ffxvr_diag.log keeps its name: it is plainly ours (Fahrenheit's own files
// there are core.log and <type name>.log), and the tools, the docs and every tester know it by that name.
public sealed unsafe partial class FFXVRModule {

    private string _log_dir = "";        // Fahrenheit's logs\<session>\ for this session ("" when not found)
    private string _log_dir_note = "";   // how it was found, or why not (for the module log)
    private string _log_dir_used = "";   // the folder the native DLL writes its logs into ("" until it answered)
    private delegate* unmanaged[Cdecl]<char*, int> _fn_log_dir;   // ABI 80

    /// <summary>init, before load_native: Fahrenheit's session logs folder for this session (see above), or "" with a note.
    /// Never throws.</summary>
    private void log_dir_find(FhModContext mod_context) {
        try {
            string? fh = mod_context.Paths.ModDir.Parent?.Parent?.FullName;   // <fahrenheit>\mods\ffxvr -> <fahrenheit>
            if (fh == null) { _log_dir_note = "the mod folder has no Fahrenheit folder above it"; return; }
            string root = Path.Join(fh, "logs");
            if (!Directory.Exists(root)) { _log_dir_note = "Fahrenheit's logs folder is not there"; return; }
            string mine = _module_type_name + ".log";   // the name FhModule gives this module's log
            string? best = null; DateTime best_t = DateTime.MinValue;
            foreach (string d in Directory.EnumerateDirectories(root)) {
                if (!DateTime.TryParseExact(Path.GetFileName(d), "yyyyMMdd_HHmmss", System.Globalization.CultureInfo.InvariantCulture,
                                            System.Globalization.DateTimeStyles.AssumeUniversal | System.Globalization.DateTimeStyles.AdjustToUniversal, out DateTime t)) continue;
                if (t <= best_t || !File.Exists(Path.Join(d, mine))) continue;
                best = d; best_t = t;
            }
            if (best == null) { _log_dir_note = $"no session folder under Fahrenheit's logs folder holds {mine}"; return; }
            DateTime started = DateTime.MinValue;
            try { started = System.Diagnostics.Process.GetCurrentProcess().StartTime.ToUniversalTime(); } catch { }
            if (started != DateTime.MinValue && best_t < started.AddSeconds(-2)) {   // (the name is the time cut to the second)
                _log_dir_note = $"the newest session folder with {mine} ({Path.GetFileName(best)}) is older than this game process";
                return;
            }
            _log_dir = best;
            _log_dir_note = $"logs\\{Path.GetFileName(best)}\\";
        }
        catch (Exception e) { _log_dir = ""; _log_dir_note = $"the search failed ({e.GetType().Name}: {e.Message})"; }
    }

    /// <summary>load_native, right after the ABI check and before any other export: the folder for the native DLL's logs.
    /// One module-log line says where FFX VR's own logs go this session (the folder's name only, not its full path).</summary>
    private void log_dir_push(string mod_dir) {
        if (_fn_log_dir == null) return;
        int r;
        fixed (char* p = _log_dir) r = _fn_log_dir(p);   // ("" is a valid empty C string: the mod folder)
        _log_dir_used = r == 1 ? _log_dir : mod_dir;
        if (r == 1)
            _logger.Info($"logs: FFX VR's own logs (ffxvr_diag.log, ffxvr_native.log) are in Fahrenheit's folder for this session, {_log_dir_note} (zip that folder for a bug report)");
        else if (r == 0)
            _logger.Warning($"logs: Fahrenheit's session logs folder was not found ({_log_dir_note}): FFX VR's own logs (ffxvr_diag.log, ffxvr_native.log) are in the mod folder this session");
        else
            _logger.Warning("logs: the native DLL had already started its log in the mod folder: FFX VR's own logs stay there this session");
    }
}
