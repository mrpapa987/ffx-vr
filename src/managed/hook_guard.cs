// SPDX-License-Identifier: MIT

namespace FFXVR;

// Hook guard (Fahrenheit 1.0, upstream #414; docs/fahrenheit-1.0.md). Fahrenheit 1.0 initialises its own runtime after every
// mod, then applies all the hooks queued at init, target by target in the order each target was first queued, and stops at
// the first insertion that fails (core/handles.cs chain_finalize). Our targets are queued first, so one failed insertion of
// ours would also leave Fahrenheit's own hooks (saves, file loading, the opening, its D3D11 set-up and with it the overlay)
// uninstalled. So:
//   - before each hook is queued at init, its target's first bytes are checked: against the exact prologue where the research
//     recorded it (docs/exe-analysis.md section 26; a mismatch: the hook is not queued, its feature is off this session, as
//     with a refused hook, and one log line says so); otherwise only for a 1-byte ret (C3 / C2), which MinHook cannot hook.
//     A jump or int3 at the entry (another program's patch) is only a warning: MinHook relocates it, so the hook is queued.
//     One more line lists every target's first bytes, so exact prologues can be pinned later;
//   - about 4 s after our init (well after Fahrenheit's commit), a timer thread checks that every target we queued starts
//     with a jump: MinHook writes E9 (EB is its short hot-patch form). It does not need the overlay, which a stopped commit
//     can leave out. One missing: looked at once more 8 s later (a slow start), then one line in the FFX VR log and in
//     ffxvr_diag.log, and a red line in the F8 header if the overlay is up.
// At init no hook is in yet (Fahrenheit only queues them until every module has initialised; its runtime initialises last),
// so the bytes read then are the game's own or another program's patch (FFX-60fps patches from its dbghelp proxy at start).
// That holds for loadPCluster 0x69B940 too, which Fahrenheit's file loader also hooks: its hook goes in at the commit, after
// our check. After the commit a jump there only says that one of the two went in (Fahrenheit's is the outer one); our other
// targets, queued after it, still show whether the commit got past it.
public sealed unsafe partial class FFXVRModule {

    private readonly List<(string name, nint addr)> _hg_queued = new();   // the init hooks queued (name, absolute address); init only
    private string _hg_bytes = "";      // init: each checked target's first bytes, for the one summary line
    private string _hg_missing = "";    // the F8 header's red line ("" when all is well); written by the timer thread (Volatile)
    private System.Threading.Timer? _hg_timer;   // the after-commit check (kept here so it is not collected)
    private int _hg_runs;                        // the timer's runs (timer thread only)

    // The prologues of docs/exe-analysis.md section 26 (the hook table; tests/pins.py compares the two). An absolute address
    // inside an instruction is left out: the exe is relocated (DYNAMIC_BASE).
    private static readonly byte[] k_pro_tgt  = { 0x55, 0x8B, 0xEC, 0x83, 0xEC, 0x0C };   // 0x89C870 target pointer draw
    private static readonly byte[] k_pro_turn = { 0x55, 0x8B, 0xEC, 0x83, 0xEC, 0x28 };   // 0x892590 turn pointer draw
    private static readonly byte[] k_pro_rsz  = { 0x55, 0x8B, 0xEC, 0x83, 0xEC, 0x0C };   // 0x599210 backbuffer re-acquire
    private static readonly byte[] k_pro_join = { 0x8B, 0x0D };                           // 0xA44B30 job join: mov ecx, [0xCDEDE4]

    /// <summary>Do the first bytes at addr equal want (at most 16)? With want null (no exact prologue on record): is the entry
    /// anything but a 1-byte ret (C3, C2 xx), which MinHook cannot hook? patched: the entry is already a jump or an int3 (E9,
    /// EB, FF 25, CC: another program's patch; MinHook relocates it). got: the first 8 bytes in hex, or "unreadable" (one
    /// guarded read; then false). No log.</summary>
    private bool prologue_matches(nint addr, byte[]? want, out string got, out bool patched) {
        got = "unreadable"; patched = false;
        if (addr == 0 || _fn_safe_read == null || (want != null && want.Length > 16)) return false;
        byte* b = stackalloc byte[16];
        if (_fn_safe_read((void*)addr, b, 16) == 0) return false;
        got = I($"{b[0]:X2} {b[1]:X2} {b[2]:X2} {b[3]:X2} {b[4]:X2} {b[5]:X2} {b[6]:X2} {b[7]:X2}");
        patched = b[0] == 0xE9 || b[0] == 0xEB || b[0] == 0xCC || (b[0] == 0xFF && b[1] == 0x25);
        if (want != null) {
            for (int i = 0; i < want.Length; i++) if (b[i] != want[i]) return false;
            return true;
        }
        return !(b[0] == 0xC3 || b[0] == 0xC2);   // no pin: refuse only a ret (tests/pins.py checks this line)
    }

    /// <summary>Init, just before a hook is queued: prologue_matches, with one log line on a mismatch (who: the feature's log
    /// prefix) or, for a target with no pinned prologue, a warning when its entry is already patched. false: do not queue it.</summary>
    private bool hook_prologue_ok(string who, string name, nint addr, byte[]? want) {
        bool ok = prologue_matches(addr, want, out string got, out bool patched);
        _hg_bytes += (_hg_bytes.Length > 0 ? "; " : "") + name + " " + got;
        if (!ok) {
            string exp = want != null ? "not " + string.Join(" ", Array.ConvertAll(want, x => I($"{x:X2}"))) : "a ret, which cannot be hooked";
            _logger.Error($"{who}: hook {name} NOT queued: its first bytes are {got}, {exp}. Its feature is off this session (Fahrenheit 1.0 stops installing hooks at the first insertion that fails, its own included)");
        }
        else if (want == null && patched)
            _logger.Warning($"{who}: hook {name}: its first bytes are {got}, already a jump or int3 (another program's patch?); queued anyway (MinHook relocates it)");
        return ok;
    }

    /// <summary>Init: a hook that was queued, for the after-commit check.</summary>
    private void hook_queued(string name, nint addr) { if (addr != 0) _hg_queued.Add((name, addr)); }

    /// <summary>End of init: one line with every checked target's first bytes, and the after-commit check started (a timer
    /// thread, 4 s from now: it must not depend on the overlay, which a stopped commit leaves out).</summary>
    private void hook_guard_init_done() {
        if (_hg_bytes.Length > 0) _logger.Info($"hook guard: {_hg_queued.Count} init hooks queued; first bytes before queueing: {_hg_bytes}");
        if (_hg_queued.Count > 0 && _fn_safe_read != null)
            _hg_timer = new System.Threading.Timer(_ => hook_guard_tick(), null, 4000, System.Threading.Timeout.Infinite);
    }

    /// <summary>Timer thread, about 4 s after init (and once more 8 s later when something is missing): does every target
    /// queued at init start with a jump? One that does not means Fahrenheit's commit stopped at or before that target, so
    /// hooks of Fahrenheit's own may be missing too. Never throws (an exception on a timer thread would end the game).</summary>
    private void hook_guard_tick() {
        try {
            var rd = _fn_safe_read;
            if (rd == null) return;
            var miss = new List<string>();
            foreach (var (name, addr) in _hg_queued) {
                byte b0 = 0;
                if (rd((void*)addr, &b0, 1) == 0) miss.Add(name + " (unreadable)");
                else if (b0 != 0xE9 && b0 != 0xEB) miss.Add(I($"{name} (starts {b0:X2})"));
            }
            if (miss.Count > 0 && ++_hg_runs == 1) { _hg_timer?.Change(8000, System.Threading.Timeout.Infinite); return; }   // a slow start: once more
            string line;
            if (miss.Count == 0) {
                line = I($"hook guard: all {_hg_queued.Count} hook targets queued at init start with a jump after Fahrenheit's commit");
                _logger.Info(line);
            } else {
                string list = string.Join(", ", miss);
                line = $"hook guard: after Fahrenheit's commit these hook targets do not start with a jump (the hook is not in): {list}. Fahrenheit stops at the first hook that fails, so some of its own hooks may be missing too (saves, file loading, its overlay): see Fahrenheit's core.log for the MinHook error";
                _logger.Error(line);
                System.Threading.Volatile.Write(ref _hg_missing, $"Hooks not installed: {list}. Some of Fahrenheit's own hooks (saves, file loading) may be missing too. The logs have the details.");
            }
            d7_log(line);
            _hg_timer?.Dispose(); _hg_timer = null;
        }
        catch (Exception e) { try { _logger.Error($"hook guard: the after-commit check failed: {e.Message}"); } catch { } }
    }
}
