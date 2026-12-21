// SPDX-License-Identifier: MIT

namespace FFXVR;

// settings-state (0.2.0-alpha.1): the settings live in Fahrenheit's global state file, not in ffxvr.ini.
//
// Fahrenheit 1.0's rule (its docs/design/state.md): a mod keeps its data in its global state (and local state), never in
// files of its own. What Fahrenheit 1.0.0 does with that file (its src/core/paths.cs, mods.cs, module.cs):
//   - it is <fahrenheit>\state\global\<mod id>\<module's full type name>, no extension: ours is
//     <fahrenheit>\state\global\ffxvr\FFXVR.FFXVRModule. The folder is made when the mod is loaded, the file (empty) the
//     first time init runs;
//   - it is opened once, just before our init, with OpenOrCreate, read and write, sharing read and write (no delete), and
//     handed to init; Fahrenheit never reads, writes, flushes or closes it, and the format is the mod's choice. So: while
//     the game runs, a tool can read it (opening it with read-write sharing) and the file cannot be deleted or renamed;
//     with the game closed it is an ordinary file.
// What we do with it:
//   - the text inside is ffxvr.ini's text as it always was (key=value lines, '#' comments, hand edits welcome with the game
//     closed), under a "[settings]" header. Lines before the first other "[name]" header are the settings (without the
//     header line itself); a later section of another name is kept as it is and written back after them, so more sections
//     can follow in later versions (tools\paths.ps1 Get-FfxvrSettingsPart reads it the same way);
//   - we keep Fahrenheit's FileStream referenced (never closed) and use the same OS handle through a FileStream of our own
//     with no buffer, so every read sees the file as it is now (a buffered stream may answer a re-read from its buffer);
//   - a save rewrites the whole file in place: one write from offset 0, padded with newlines up to the old length (a crash
//     before the truncation leaves only blank lines after the new text, which read as nothing), then SetLength, then a
//     flush to disk (FlushFileBuffers: Fahrenheit never flushes it, and the process may end without closing it). A
//     process crash cannot split one WriteFile call, so the file holds the old or the new text. Only a power cut in the
//     middle of a save could leave a damaged file: no backup copy is kept for that (the old temp-file-and-move needed a
//     second file next to the first, which this rule is about); a damaged file is set aside instead (below);
//   - a damaged file (NUL bytes, or text with no setting, comment or section in it) is copied byte for byte to
//     <state file>.bad (or .bad-<time> when that exists; never overwritten) in the same folder, which is ours
//     (Fahrenheit makes state\global\ffxvr\ for this mod), logged, and the settings start from the defaults. When the
//     copy cannot be made, the file is left alone and nothing is saved this session; when it can, the damaged file is
//     emptied at once (so it is not copied again at every launch of a session that saves nothing);
//   - the first launch of this build migrates: when the global state has no settings and mods\ffxvr\ffxvr.ini exists,
//     the ini's text is copied in once (a "[name]" line in it as a comment, so no key after it is cut off), read back,
//     and only then is the ini renamed to ffxvr.ini.migrated (or
//     .migrated-<time>; never deleted, never read again), with one line in the module log and in ffxvr_diag.log. When
//     the write or the read-back fails, the state file is put back as it was (no settings), the ini stays, and nothing
//     is saved this session, so the next launch tries again. When both have settings, the global state wins and the
//     ini is ignored (one line a launch).
public sealed unsafe partial class FFXVRModule {

    private const string k_gs_section = "[settings]";
    private const long k_gs_max = 16L << 20;   // a settings text is ~10 KB; a bigger file is not read whole
    private FileStream? _gs_fh;      // Fahrenheit's FileStream of our global state file: kept referenced, never closed
    private FileStream? _gs;         // the same handle, unbuffered: every read and write of the settings
    private string _gs_path = "";    // the file's full path, for the log lines and the .bad copy
    private string _gs_all = "";     // the whole file's text as we last read or wrote it: a hand edit is a difference
    private string _gs_rest = "";    // the sections after the settings that this build does not know, kept as they are
    private string _mod_dir = "";    // the mod folder (the old ffxvr.ini; bone_labels.txt of older builds)
    private bool _gs_hold;           // this session saves nothing: the file could not be read, or set aside, or migrated

    /// <summary>The settings part of the state file's text: every line before the first section header other than
    /// [settings] (any letter case), without the [settings] lines themselves. rest: that header and all after it.</summary>
    private static string gs_split(string all, out string rest) {
        var sb = new System.Text.StringBuilder(all.Length); rest = "";
        int i = 0;
        while (i < all.Length) {
            int nl = all.IndexOf('\n', i); int end = nl < 0 ? all.Length : nl + 1;
            string t = all.Substring(i, end - i).Trim();
            bool header = t.Length >= 2 && t[0] == '[' && t[t.Length - 1] == ']';
            if (header && !t.Equals(k_gs_section, StringComparison.OrdinalIgnoreCase)) { rest = all.Substring(i); break; }
            if (!header) sb.Append(all, i, end - i);
            i = end;
        }
        return sb.ToString();
    }

    /// <summary>The whole file as we write it: the header, the settings text (ini_text, or a hand-edited text kept as it
    /// is), then any section we do not know.</summary>
    private string gs_compose(string settings) {
        string s = k_gs_section + "\n" + settings;
        if (_gs_rest.Length > 0) s += (s.EndsWith('\n') ? "" : "\n") + _gs_rest;
        return s;
    }

    /// <summary>The old ini's text with every line that reads as a section header (gs_split's rule) turned into a comment
    /// ("# " in front); every other character as it was.</summary>
    private static string gs_headers_commented(string text) {
        var sb = new System.Text.StringBuilder(text.Length + 16);
        int i = 0;
        while (i < text.Length) {
            int nl = text.IndexOf('\n', i); int end = nl < 0 ? text.Length : nl + 1;
            string t = text.Substring(i, end - i).Trim();
            if (t.Length >= 2 && t[0] == '[' && t[t.Length - 1] == ']') sb.Append("# ");
            sb.Append(text, i, end - i);
            i = end;
        }
        return sb.ToString();
    }

    /// <summary>Damaged: a NUL anywhere (what a power cut leaves), or text in which no line is a setting, a comment or a
    /// section header (not a settings text at all). Blank is not damaged: it is a new file.</summary>
    private static bool gs_damaged(string all) {
        if (all.IndexOf('\0') >= 0) return true;
        bool any = false;
        foreach (string raw in all.Split('\n')) {
            string t = raw.Trim(); if (t.Length == 0) continue;
            if (t[0] == '#' || t[0] == ';' || t.IndexOf('=') > 0 || (t[0] == '[' && t[t.Length - 1] == ']')) return false;
            any = true;
        }
        return any;
    }

    /// <summary>The file's bytes, read through our handle from offset 0. false (with the reason) on an I/O error or a
    /// file over k_gs_max.</summary>
    private bool gs_read_bytes(out byte[] bytes, out string err) {
        bytes = Array.Empty<byte>(); err = "";
        try {
            FileStream fs = _gs!;
            long len = fs.Length;
            if (len > k_gs_max) { err = $"the file is {len} bytes, more than a settings file can be"; return false; }
            byte[] buf = new byte[(int)len];
            fs.Seek(0, SeekOrigin.Begin);
            int got = 0;
            while (got < buf.Length) { int n = fs.Read(buf, got, buf.Length - got); if (n <= 0) break; got += n; }
            if (got < buf.Length) Array.Resize(ref buf, got);
            bytes = buf; return true;
        }
        catch (Exception e) { err = e.GetType().Name + ": " + e.Message; return false; }
    }

    /// <summary>The file's text: UTF-8, or what its byte order mark says (as File.ReadAllText read ffxvr.ini).</summary>
    private static string gs_text(byte[] bytes) {
        using var sr = new StreamReader(new MemoryStream(bytes, false), new System.Text.UTF8Encoding(false), true);
        return sr.ReadToEnd();
    }

    private bool gs_read(out string text, out string err) {
        text = "";
        if (!gs_read_bytes(out byte[] b, out err)) return false;
        text = gs_text(b); return true;
    }

    /// <summary>Replaces the whole file with text (UTF-8, no byte order mark), in place (see the top of this file). Throws on
    /// an I/O error. Under _ini_lock, or at init.</summary>
    private void gs_write_all(string text) {
        FileStream fs = _gs!;
        byte[] b = new System.Text.UTF8Encoding(false).GetBytes(text);
        long old = fs.Length;
        byte[] w = b;
        if (old > b.Length && old <= k_gs_max) {
            w = new byte[(int)old];
            Array.Copy(b, w, b.Length);
            for (int i = b.Length; i < w.Length; i++) w[i] = (byte)'\n';
        }
        fs.Seek(0, SeekOrigin.Begin);
        fs.Write(w, 0, w.Length);
        fs.SetLength(b.Length);
        fs.Flush(true);
        _gs_all = text;
    }

    /// <summary>One line for ffxvr_diag.log, written at the first ready frame (the native DLL is not loaded at init).</summary>
    private void diag_note_add(string line) { _ini_diag_note = _ini_diag_note == null ? line : _ini_diag_note + "\n" + line; }

    private string gs_stamp() => DateTime.Now.ToString("yyyyMMdd-HHmmss", CI);

    /// <summary>A damaged state file, byte for byte, as the state file's name + .bad (or .bad-time), never over an existing file.
    /// false: no copy could be made (the caller then leaves the file alone and saves nothing).</summary>
    private bool gs_set_aside(byte[] bytes, string why) {
        string bad = _gs_path + ".bad";
        try {
            if (File.Exists(bad)) bad = _gs_path + ".bad-" + gs_stamp();
            using (var f = new FileStream(bad, FileMode.CreateNew, FileAccess.Write, FileShare.None)) { f.Write(bytes, 0, bytes.Length); f.Flush(true); }
        }
        catch (Exception e) {
            string l = $"settings: Fahrenheit's global state file {_gs_path} looks damaged ({why}) and a copy could not be kept ({e.GetType().Name}: {e.Message}): it is left as it is, this session uses the defaults and saves nothing. With the game closed, move the file somewhere else (it is your old settings) and start again";
            _logger.Warning(l); diag_note_add(l);
            _ini_note = "Your settings file looks damaged and could not be copied: this session uses the defaults and saves nothing (FFX VR's module log says where it is)";
            return false;
        }
        string m = $"settings: Fahrenheit's global state file looked damaged ({why}): kept as {Path.GetFileName(bad)} next to it, and the settings start from the defaults";
        _logger.Warning(m); diag_note_add(m);
        _ini_note = $"Your settings file looked damaged: it is kept as {Path.GetFileName(bad)} (next to it, in Fahrenheit's state\\global\\ffxvr folder) and the defaults are used";
        return true;
    }

    /// <summary>The old ffxvr.ini (the mod folder) into the global state, once. 1: done (raw = the ini's text, already in
    /// the state file); 0: there is no old ini with settings in it; -1: the ini could not be read, -2: the global state
    /// could not be written (raw = the ini's text, to use this session). On -1 / -2 the ini is left as it is and nothing is
    /// saved this session, so the next launch tries again.</summary>
    private int gs_migrate(ref string raw) {
        string ini = Path.Combine(_mod_dir, "ffxvr.ini");
        if (!File.Exists(ini)) return 0;
        string text = ""; Exception? last = null;
        for (int attempt = 0; attempt < 10; attempt++) {   // the previous game process may still hold the file (the only place that sleeps)
            try { text = File.ReadAllText(ini); last = null; break; }
            catch (FileNotFoundException) { return 0; }
            catch (Exception e) when (e is IOException || e is UnauthorizedAccessException) { last = e; System.Threading.Thread.Sleep(100); }
        }
        if (last != null) {
            string l = $"settings: the old {ini} could not be read to move it into Fahrenheit's global state ({last.Message}): this session uses the defaults and saves nothing; the next launch tries again";
            _logger.Warning(l); diag_note_add(l);
            _ini_note = "Your settings (the old ffxvr.ini) could not be read to move them: this session uses the defaults and saves nothing. Restart the game";
            return -1;
        }
        int n = ini_kv(text).Count;
        if (n > 0 && text.IndexOf('\0') >= 0) {   // keys and NUL bytes: not moved, and said in F8 (the defaults win from the first save on)
            string l = $"settings: the old {ini} has {n} keys but NUL bytes in it (damaged): not moved and left as it is; the defaults are used. To keep its values, remove the NUL bytes with the game closed and delete {_gs_path}, then start again";
            _logger.Warning(l); diag_note_add(l);
            _ini_note = "Your old ffxvr.ini looks damaged (NUL bytes) and was not moved: the defaults are used. It is left as it is in the mod folder (FFX VR's module log says more)";
            return 0;
        }
        if (n == 0) {
            _logger.Info($"settings: the old {ini} has no settings in it: not moved, left as it is; the defaults are used");
            return 0;
        }
        // A line of the ini that reads as a section header ("[name]": no key, so never read by ini_kv) would end the settings
        // part in the state file (gs_split) and hide every key after it: it goes in as a comment.
        text = gs_headers_commented(text);
        try {
            gs_write_all(gs_compose(text));
            if (!gs_read(out string back, out string err)) throw new IOException("read back: " + err);
            if (gs_split(back, out _).TrimEnd('\r', '\n') != text.TrimEnd('\r', '\n')) throw new IOException("read back: the text differs");
        }
        catch (Exception e) {
            // The state file had no settings before: put it back that way (empty, or only its later sections), so that a copy
            // that was written but not verified is not taken for the settings at the next launch, which tries again.
            string undo;
            try { gs_write_all(_gs_rest.Length > 0 ? gs_compose("") : ""); undo = "the state file is back as it was"; }
            catch (Exception u) { undo = $"the state file could not be put back ({u.GetType().Name}: {u.Message})"; }
            string l = $"settings: could not write ffxvr.ini's settings into Fahrenheit's global state {_gs_path} ({e.GetType().Name}: {e.Message}; {undo}): ffxvr.ini's values are used this session, nothing is saved, and ffxvr.ini is left as it is (the next launch tries again)";
            _logger.Warning(l); diag_note_add(l);
            _ini_note = "Your settings could not be moved into Fahrenheit's state folder: this session uses them but saves nothing. Restart the game";
            raw = text; return -2;
        }
        string moved = ini + ".migrated", how;
        try {
            if (File.Exists(moved)) moved = ini + ".migrated-" + gs_stamp();
            File.Move(ini, moved);   // a rename: never a delete, never over an existing file
            how = $"the old file was renamed to {Path.GetFileName(moved)} (kept, never read again)";
        }
        catch (Exception e) { how = $"the old file could not be renamed ({e.GetType().Name}: {e.Message}): it stays, and is ignored from now on"; }
        string m = $"settings: moved ffxvr.ini ({n} keys) into Fahrenheit's global state {_gs_path}, once; {how}. Change settings in F8; edit that file by hand only with the game closed";
        _logger.Info(m); diag_note_add(m);
        raw = text; return 1;
    }

    /// <summary>Both have settings: the global state wins, the old ini is not read (one line a launch).</summary>
    private void gs_old_ini_note() {
        string ini = Path.Combine(_mod_dir, "ffxvr.ini");
        if (!File.Exists(ini)) return;
        string l = $"settings: an old ffxvr.ini is in the mod folder, but Fahrenheit's global state {_gs_path} has the settings: those are used and ffxvr.ini is ignored (rename or delete it with the game closed to stop this line)";
        _logger.Info(l); diag_note_add(l);
    }

    /// <summary>Init: our handle on the global state file, then its settings text (a damaged file set aside, the old ini
    /// migrated). Returns the settings text to parse, or null when there is nothing to parse (the defaults). _gs_hold: this
    /// session saves nothing (a read or a migration failed; the next launch tries again).</summary>
    private string? gs_open(FileStream global_state_file) {
        _gs_fh = global_state_file;
        _gs_path = _gs_fh.Name;
        _gs = new FileStream(_gs_fh.SafeFileHandle, FileAccess.ReadWrite, 1);   // bufferSize 1: no buffer (Fahrenheit's stream is not used again)
        if (!gs_read_bytes(out byte[] bytes, out string err)) {
            string l = $"settings: could not read Fahrenheit's global state file {_gs_path} ({err}): this session uses the defaults and saves nothing";
            _logger.Warning(l); diag_note_add(l);
            _ini_note = "Your settings could not be read: this session uses the defaults and saves nothing (FFX VR's module log says why)";
            _gs_hold = true; return null;
        }
        string all = gs_text(bytes);
        _gs_all = all;   // the file as it is (a damaged one too, until the first save replaces it: a save checks against this)
        if (gs_damaged(all)) {
            if (!gs_set_aside(bytes, all.IndexOf('\0') >= 0 ? "NUL bytes in it" : "no setting in it")) { _gs_hold = true; return null; }
            all = "";   // its settings are not read: the defaults (or the migration below)
            // The copy is made and flushed: empty the damaged file now, so a session that saves nothing (a migration that
            // fails below) does not leave it to be copied aside again at every launch.
            try { gs_write_all(""); }
            catch (Exception e) { _logger.Warning($"settings: the damaged {_gs_path} could not be emptied after its copy ({e.GetType().Name}: {e.Message}); the first save rewrites it"); }
        }
        string raw = gs_split(all, out _gs_rest);
        if (ini_kv(raw).Count > 0) { gs_old_ini_note(); return raw; }
        int m = gs_migrate(ref raw);
        if (m == -1) { _gs_hold = true; return null; }
        if (m == -2) { _gs_hold = true; return raw; }   // the ini's values, this session only
        if (m == 1) return raw;
        _logger.Info($"settings: none saved yet in Fahrenheit's global state ({_gs_path}); the defaults, written there at the first settings change");
        return null;
    }
}
