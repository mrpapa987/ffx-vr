// SPDX-License-Identifier: MIT

namespace FFXVR;

// Hook guard (Fahrenheit 1.0, upstream #414; docs/fahrenheit-1.0.md). Fahrenheit 1.0 initialises its own runtime after every
// mod, then applies all the hooks queued at init, target by target in the order each target was first queued, and stops at
// the first insertion that fails (core/handles.cs chain_finalize). Our targets are queued first, so one failed insertion of
// ours would also leave Fahrenheit's own hooks (saves, file loading, the opening, its overlay) uninstalled. So:
//   - before each hook is queued at init, its target's first bytes are compared with the prologue we expect: the exact bytes
//     where the research recorded them, otherwise only "not patched already" (no jmp, ret or int3 at the entry). On a
//     mismatch the hook is not queued, the feature that needs it is off this session (as with a refused hook), and one log
//     line says so. One more line lists every target's first bytes, so exact prologues can be pinned later;
//   - at the first frame (after Fahrenheit's commit) every target we queued must start with a jump: MinHook writes E9 (EB is
//     its short hot-patch form). One that does not: one log line, and a red line in the F8 header.
// At init no hook is in yet (Fahrenheit only queues them until every module has initialised; its runtime initialises last),
// so the bytes read then are the game's own or another program's patch (FFX-60fps patches from its dbghelp proxy at start).
// That holds for loadPCluster 0x69B940 too, which Fahrenheit's file loader also hooks: its hook goes in at the commit, after
// our check. After the commit a jump there only says that one of the two went in (Fahrenheit's is the outer one); our other
// targets, queued after it, still show whether the commit got past it.
public sealed unsafe partial class FFXVRModule {

    private readonly List<(string name, nint addr)> _hg_queued = new();   // the init hooks queued (name, absolute address)
    private bool _hg_checked;
    private string _hg_bytes = "";      // init: each checked target's first bytes, for the one summary line
    private string _hg_missing = "";    // the F8 header's red line ("" when every queued target starts with a jump)

    // The prologues the research recorded (docs/research-2026-10-24 exe-battle-ui.md and SYNTHESIS.md). An absolute address
    // inside an instruction is left out: the exe is relocated (DYNAMIC_BASE).
    private static readonly byte[] k_pro_tgt  = { 0x55, 0x8B, 0xEC, 0x83, 0xEC, 0x0C };   // 0x89C870 target pointer draw
    private static readonly byte[] k_pro_turn = { 0x55, 0x8B, 0xEC, 0x83, 0xEC, 0x28 };   // 0x892590 turn pointer draw
    private static readonly byte[] k_pro_rsz  = { 0x55, 0x8B, 0xEC, 0x83, 0xEC, 0x0C };   // 0x599210 backbuffer re-acquire
    private static readonly byte[] k_pro_join = { 0x8B, 0x0D };                           // 0xA44B30 job join: mov ecx, [0xCDEDE4]

    /// <summary>Do the first bytes at addr equal want (at most 16)? With want null: is the entry not already a jmp, ret or
    /// int3 (E9, EB, FF 25, C3, C2, CC)? got: the first 8 bytes in hex, or "unreadable" (one guarded read). No log.</summary>
    private bool prologue_matches(nint addr, byte[]? want, out string got) {
        got = "unreadable";
        if (addr == 0 || _fn_safe_read == null || (want != null && want.Length > 16)) return false;
        byte* b = stackalloc byte[16];
        if (_fn_safe_read((void*)addr, b, 16) == 0) return false;
        got = I($"{b[0]:X2} {b[1]:X2} {b[2]:X2} {b[3]:X2} {b[4]:X2} {b[5]:X2} {b[6]:X2} {b[7]:X2}");
        if (want != null) {
            for (int i = 0; i < want.Length; i++) if (b[i] != want[i]) return false;
            return true;
        }
        return !(b[0] == 0xE9 || b[0] == 0xEB || b[0] == 0xC3 || b[0] == 0xC2 || b[0] == 0xCC || (b[0] == 0xFF && b[1] == 0x25));
    }

    /// <summary>Init, just before a hook is queued: prologue_matches, and on a mismatch one log line (who: the feature's log
    /// prefix). false: do not queue it.</summary>
    private bool hook_prologue_ok(string who, string name, nint addr, byte[]? want) {
        bool ok = prologue_matches(addr, want, out string got);
        _hg_bytes += (_hg_bytes.Length > 0 ? "; " : "") + name + " " + got;
        if (!ok) {
            string exp = want != null ? "not " + string.Join(" ", Array.ConvertAll(want, x => I($"{x:X2}"))) : "already a jump, ret or int3 (another program's patch?)";
            _logger.Error($"{who}: hook {name} NOT queued: its first bytes are {got}, {exp}. Its feature is off this session (Fahrenheit 1.0 stops installing hooks at the first insertion that fails, its own included)");
        }
        return ok;
    }

    /// <summary>Init: a hook that was queued, for the first-frame check.</summary>
    private void hook_queued(string name, nint addr) { if (addr != 0) _hg_queued.Add((name, addr)); }

    /// <summary>End of init: one line with every checked target's first bytes.</summary>
    private void hook_guard_init_done() {
        if (_hg_bytes.Length > 0) _logger.Info($"hook guard: {_hg_queued.Count} init hooks queued; first bytes before queueing: {_hg_bytes}");
    }

    /// <summary>Render thread, the first frame (Fahrenheit's commit is over: modules draw only after it). One that does not
    /// start with a jump means the commit stopped at or before that target: hooks of Fahrenheit's own may be missing too.</summary>
    private void hook_guard_check() {
        if (_hg_checked) return;
        _hg_checked = true;
        if (_fn_safe_read == null || _hg_queued.Count == 0) return;
        var miss = new List<string>();
        foreach (var (name, addr) in _hg_queued) {
            byte b0 = 0;
            bool read_ok = _fn_safe_read((void*)addr, &b0, 1) != 0;
            if (!read_ok) miss.Add(name + " (unreadable)");
            else if (b0 != 0xE9 && b0 != 0xEB) miss.Add(I($"{name} (starts {b0:X2})"));
        }
        if (miss.Count == 0) { _logger.Info(I($"hook guard: all {_hg_queued.Count} hook targets queued at init start with a jump after Fahrenheit's commit")); return; }
        string list = string.Join(", ", miss);
        _logger.Error($"hook guard: after Fahrenheit's commit these hook targets do not start with a jump (the hook is not in): {list}. Fahrenheit stops at the first hook that fails, so some of its own hooks may be missing too; its log has the MinHook error");
        _hg_missing = $"Hooks not installed: {list}. Some of Fahrenheit's own hooks (saves, file loading) may be missing too. The logs have the details.";
    }
}
