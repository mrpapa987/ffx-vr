// SPDX-License-Identifier: MIT

namespace FFXVR;

// fh-polish (0.2.0-alpha.2): the player's own data in Fahrenheit's state folder for the mod, not in the mod folder.
//
// The mod folder (<fahrenheit>\mods\ffxvr\) is the mod's install: Fahrenheit's mod manager copies a mod's zip over it, and
// our install-mod.ps1 -Uninstall -Purge deletes it. Fahrenheit's rule (its docs/design/state.md) is that a mod keeps its data
// in its state, never in files of its own elsewhere. What Fahrenheit 1.0.0 does with the state folder (its src/core/paths.cs
// get_for_module, mods.cs initialize; docs/design/install-structure.md, "state"):
//   - <fahrenheit>\state\global\<mod id>\ is made for each mod (Directory.CreateDirectory) when its modules are loaded, and
//     the module's global state file, <module's full type name>, is opened in it before init: ours is
//     state\global\ffxvr\FFXVR.FFXVRModule (settings_state.cs). The folder is the mod's own: named after its id;
//   - nothing in Fahrenheit, its mod manager or its launcher deletes, cleans, copies, lists or hashes anything under state\
//     (the manager's only deletes are its own temporary folders; the save-set hash is made from the mods' ids, not files);
//     Fahrenheit opens only the module's state file there, by its full name, so a subfolder next to it is never looked at.
// So the player's own data lives there, in subfolders next to the state file:
//   hands\<pack>\    hand packs the player made (tools\import-hands.ps1) or copied in; the two shipped packs stay in the mod
//                    folder (they are part of the mod); a name in both places: the player's own copy is used, one log line
//   fmvdepth\        the FMV depth (tools\convert-fmv-depth.ps1): looked for there first, then in the mod folder
//   bone_labels.txt  a developer's bone labels (read there first, then from the mod folder; saved there)
// The folder is the directory of the global state file Fahrenheit hands to init (its FileStream's name), checked to be
// ...\state\global\ffxvr; anything else and only the mod folder is used, as before. The native DLL reads fmvdepth\ too: it
// is told the folder with ffxvr_data_dir (ABI 81) right after ffxvr_log_dir.
// The developer captures (BMP / DDS pictures, bone captures) are diagnostics: the native DLL writes them into this session's
// logs folder with its logs (log_dir.cs), the mod folder only when that folder is not known.
//
// The move, at every start (it finds nothing to do once done): the player's own hand pack folders (every folder under the
// mod folder's hands\ with a hand.json or a .glb in it, but the two shipped ones) and fmvdepth\ are renamed into the state
// folder: Directory.Move, one rename each (both are under <fahrenheit>; a move to another drive throws and is not made).
// Nothing is copied and nothing is deleted. A folder whose name is already taken in the state folder is left where it is,
// and so is one that cannot be renamed (a file in it held open, a link to another drive): it is read from the mod folder
// as before, and one line each start says so. What moved: one line in the module log and in ffxvr_diag.log.
public sealed unsafe partial class FFXVRModule {

    private string _data_dir = "";   // <fahrenheit>\state\global\ffxvr ("" when not known: the mod folder only, as before)
    private delegate* unmanaged[Cdecl]<char*, int> _fn_data_dir;   // ABI 81

    /// <summary>The state folder for the player's data (the global state file's folder, when it is ...\state\global\ffxvr),
    /// or "".</summary>
    private static string data_dir_of(string state_file) {
        if (string.IsNullOrEmpty(state_file)) return "";
        string? dir = Path.GetDirectoryName(Path.GetFullPath(state_file));
        if (string.IsNullOrEmpty(dir)) return "";
        DirectoryInfo d = new(dir);
        if (!string.Equals(d.Name, "ffxvr", StringComparison.OrdinalIgnoreCase)
            || !string.Equals(d.Parent?.Name, "global", StringComparison.OrdinalIgnoreCase)
            || !string.Equals(d.Parent?.Parent?.Name, "state", StringComparison.OrdinalIgnoreCase)) return "";
        return d.Exists ? d.FullName : "";
    }

    /// <summary>init, before the settings: the state folder, then the player's own data moved into it from the mod folder
    /// (see the top of this file). Never throws.</summary>
    private void data_init(FhModContext mod_context, FileStream global_state_file) {
        try {
            _data_dir = data_dir_of(global_state_file.Name);
            if (_data_dir.Length == 0) {
                _logger.Warning($"data: Fahrenheit's state folder for FFX VR was not found (the global state file is {global_state_file.Name}): your own hand packs and 3D movie depth are read from the mod folder only");
                return;
            }
            _logger.Info($"data: your own hand packs and 3D movie depth are kept in Fahrenheit's state folder, {_data_dir} (hands\\, fmvdepth\\)");
            data_migrate(mod_context.Paths.ModDir.FullName);
        }
        catch (Exception e) { _logger.Warning($"data: the state folder could not be set up ({e.GetType().Name}: {e.Message}); your own data is read from where it is"); }
    }

    /// <summary>The player's own hand packs and fmvdepth\ renamed from the mod folder into the state folder (never copied,
    /// never deleted).</summary>
    private void data_migrate(string mod_dir) {
        if (_data_dir.Length == 0 || string.IsNullOrEmpty(mod_dir)) return;
        var moved = new List<string>(); var left = new List<string>();
        data_move(Path.Join(mod_dir, "fmvdepth"), Path.Join(_data_dir, "fmvdepth"), "fmvdepth\\", moved, left);
        string hands = Path.Join(mod_dir, "hands");
        string[] packs = Array.Empty<string>();
        try { if (Directory.Exists(hands)) packs = Directory.GetDirectories(hands); }
        catch (Exception e) { left.Add($"hands\\ (could not be listed: {e.Message})"); }
        Array.Sort(packs, StringComparer.OrdinalIgnoreCase);
        foreach (string p in packs) {
            string id = Path.GetFileName(p.TrimEnd('\\', '/'));
            if (id.Length == 0 || id[0] == '.' || Array.Exists(HandPackJson.Shipped, s => string.Equals(s, id, StringComparison.OrdinalIgnoreCase))) continue;
            bool pack;
            try { pack = File.Exists(Path.Join(p, "hand.json")) || Directory.GetFiles(p, "*.glb").Length > 0; } catch (Exception) { pack = false; }
            if (!pack) continue;   // (not a hand pack: a folder of the player's own, left alone)
            string to = Path.Join(_data_dir, "hands");
            try { Directory.CreateDirectory(to); }
            catch (Exception e) { left.Add($"hands\\{id}\\ ({e.GetType().Name}: {e.Message})"); continue; }
            data_move(p, Path.Join(to, id), "hands\\" + id + "\\", moved, left);
        }
        if (moved.Count > 0) {
            string m = $"data: moved your own data from the mod folder into Fahrenheit's state folder {_data_dir}: {string.Join(", ", moved)} (renamed: nothing copied or deleted)";
            _logger.Info(m); diag_note_add(m);
        }
        if (left.Count > 0) {
            string m = $"data: left in the mod folder and still read from there: {string.Join(", ", left)}. To move it yourself, with the game closed: into {_data_dir}";
            _logger.Warning(m); diag_note_add(m);
        }
    }

    /// <summary>One folder renamed, unless the target is taken or the rename fails (then it stays where it is).</summary>
    private static void data_move(string from, string to, string what, List<string> moved, List<string> left) {
        if (!Directory.Exists(from)) return;
        if (Directory.Exists(to) || File.Exists(to)) { left.Add(what + " (Fahrenheit's state folder already has one)"); return; }
        try { Directory.Move(from, to); moved.Add(what); }
        catch (Exception e) { left.Add($"{what} (not moved: {e.GetType().Name}: {e.Message})"); }
    }

    /// <summary>load_native, right after log_dir_push: the state folder for the native DLL's reads (fmvdepth\).</summary>
    private void data_dir_push() {
        if (_fn_data_dir == null || _data_dir.Length == 0) return;
        int r;
        fixed (char* p = _data_dir) r = _fn_data_dir(p);
        if (r != 1) _logger.Warning($"data: the native DLL could not use Fahrenheit's state folder ({_data_dir}: not a folder, or its path is too long): it reads 3D movie depth from the mod folder only");
    }

    /// <summary>A file of the player's data: under the state folder when it is there, else under the mod folder (old
    /// installs, a folder that could not be moved). rel: e.g. fmvdepth\opn_us.fvd. "" when neither folder is known.</summary>
    private static string data_file(string data_dir, string mod_dir, string rel) {
        if (data_dir.Length > 0) {
            string p = Path.Join(data_dir, rel);
            if (File.Exists(p) || mod_dir.Length == 0) return p;
        }
        return mod_dir.Length > 0 ? Path.Join(mod_dir, rel) : "";
    }
}
