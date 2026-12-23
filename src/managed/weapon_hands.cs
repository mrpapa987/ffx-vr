// SPDX-License-Identifier: MIT

namespace FFXVR;

// Weapon hands (28 Nov 2026, branch weapon-hands; native ffxvr_wpnh.h, ABI 75; docs/design-notes.md "Weapon hands, stages 1, 2
// and 2b"). In a first-person battle the followed character's weapon (his weapon record of hand 0) is drawn in the right
// controller and his armour model (hand 1) in the left, at true scale, while he stands in place; the game's own animation takes
// them back for attacks, moves, skills, throws (Wakka's ball) and Lulu's doll. With Tidus's swing gesture or Auron's strike the
// targets on, the weapon stays in the hand through that overdrive's input window. The VR hands need not be drawn (battles have
// none, and vr_hands=0 works too): native latches the controllers' poses at every tick.
// This file reads the game each frame of such a battle (one guarded read of the followed character's Chr record, his two weapon
// records, the frame's actor-table snapshot, and for Tidus and Auron the command cue: is his running command his overdrive) and
// walks each model's index-buffer chain when its identity changes (a weapon change gives a new +0x830 and model id; a swap or a
// battle start loads the model again), every frame for the first second of an identity (segments whose GPU buffers come late),
// then every 2 s, keeping the keys it has until a walk reads whole; native runs the rule (wpnh::Rule) and moves the draws
// (carry's slots 0 and 1, F_GRIP). A read that fails for a frame or three resends the last good push. Nothing is written to the game.
// ini (F8 > Battle > Weapons): weapon_hands (1), weapon_hands_armour (1), weapon_hands_od (1: Swordplay and Bushido windows);
// Developer: weapon_hands_od_sword (1: in those windows the swing and the strikes are measured on the sword as it is drawn, from
// the weapon's root along its blade out to its tip, ffxvr_odsword.h; 0: Tidus's swing at the hand and Auron's targets by the
// settings' blade line, as before od-sword. Either way the sword keeps its tuned grip in the window: od-sword2, 19 Dec 2026. It
// replaces weapon_hands_od_tip, which is read and ignored), and per character
// weapon_grip_<name>=x,y,z,a,b,c,blade and armour_grip_<name>=x,y,z,a,b,c (cm in the controller's grip frame; degrees about the
// hand bone's y, x, z: ffxvr_wpnh.h grip_matrix; blade cm), tuned in F8 > Developer > Weapons for the character you look through.
public sealed unsafe partial class FFXVRModule {

    private bool _wh_on = true, _wh_armour = true, _wh_od = true, _wh_sword = true;
    private static readonly string[] k_wh_names = { "tidus", "yuna", "auron", "kimahri", "wakka", "lulu", "rikku" };
    private static readonly string[] k_wh_title = { "Tidus", "Yuna", "Auron", "Kimahri", "Wakka", "Lulu", "Rikku" };
    // = ffxvr_wpnh.h k_seed / k_arm_seed (wpnh_chk pins the two tables equal)
    private static readonly float[][] k_wh_seed = {
        new[] {  1.4f,  0.0f, 0.0f,    0f,  -5f,  -94f, 100f },   // Tidus (od-sword2: c was 176, his weapon bone's; his sword's draws are a quarter turn about z from it)
        new[] {  1.8f, -0.6f, 0.9f, -101f,  12f,  -88f,   0f },   // Yuna
        new[] {  3.5f,  0.1f, 0.0f,  -43f,  -5f, -104f, 120f },   // Auron
        new[] { -0.1f,  0.0f, 0.0f,    0f,   3f, -175f,   0f },   // Kimahri
        new[] { -6.0f,  0.0f, 0.0f,    0f,   0f,    0f,   0f },   // Wakka (a guess)
        new[] { -3.0f,  0.0f, 0.0f,    0f,   0f,    0f,   0f },   // Lulu (a guess)
        new[] {  3.5f,  0.0f, 0.0f,    0f,   0f,    0f,   0f },   // Rikku (a guess)
    };
    private static readonly float[] k_wh_arm_seed = { 0.0f, -7.5f, 13.0f, 0f, 0f, 0f };
    // od-sword2: Tidus's built-in guess before 19 Dec 2026. An ini line with exactly these numbers was never tuned: it reads as the new guess.
    private static readonly float[] k_wh_seed_tidus_old = { 1.4f, 0.0f, 0.0f, 0f, -5f, 176f, 100f };
    private readonly float[][] _wh_grip = new float[7][], _wh_arm = new float[7][];
    private bool _wh_tables_init;

    // = native wpnh::Hand / wpnh::Push (x86; 88 and 216 bytes: ffxvr_wpnh.h's static_assert; native checks bytes at every push)
    [StructLayout(LayoutKind.Sequential)] private struct WhHand {
        public int slot; public uint model; public int model_id; public int hide; public float alpha; public int attached; public fixed float root[3];
        public int nkeys; public int kslot; public uint kmodel; public int kmodel_id; public int kbattle; public int navoid; public fixed float grip[7];
    }
    [StructLayout(LayoutKind.Sequential)] private struct WhPush { public int bytes, flags, battle, chr, motion, idle, cflags; public fixed float root[3]; public WhHand h0, h1; }
    private const int k_wh_keys = 16, k_wh_avoid = 8, k_wh_chr_len = 0xDD0;
    private const int k_whf_on = 1, k_whf_armour = 2, k_whf_od = 4, k_whf_sword = 8, k_whf_log = 16, k_whf_idtest = 32, k_whf_line = 64;   // = wpnh::F_*
    private const int k_whc_rides = 1, k_whc_off0 = 2, k_whc_off1 = 4, k_whc_dead = 8, k_whc_stone = 16, k_whc_tag = 32, k_whc_odcmd = 64;   // = wpnh::C_*
    private const double k_wh_keys_age = 2.0, k_wh_keys_fresh = 1.0;   // = wpnh::k_keys_age_s, k_keys_fresh_s
    private const int k_wh_keep = 3;              // frames a failed read resends the last good push (review N4; = wpnh::k_od_keep)
    // the command cue (battle_vis.cs's k_bv_cue / k_bv_cue_count: the exe's statics, 0x48 bytes each: +0 the actor, +2 the group in
    // play, groups of 0x10 from +8 whose first u16 is the command list's id): Swordplay 0x3119 (Tidus), Bushido 0x311B (Auron)
    private const int k_wh_cue = 0xD2AC70, k_wh_cue_count = 0xD2BDE1, k_wh_cue_tidus = 0x3119, k_wh_cue_auron = 0x311B;
    private const double k_wh_odcmd_s = 3.0;     // the overdrive command seen this recently counts (the cue entry may go before 0x78)

    private delegate* unmanaged[Cdecl]<WhPush*, uint*, float*, int> _fn_wpnh_set;   // ABI 75
    private delegate* unmanaged[Cdecl]<float*, int, byte*> _fn_wpnh_status;          // ABI 75
    private byte* _wh_chr; private uint* _wh_keys, _wh_q; private byte* _wh_seg; private float* _wh_avoid;   // kept for the session
    private readonly int[] _wh_nk = new int[2], _wh_kslot = { -1, -1 }, _wh_kmid = new int[2], _wh_kbattle = new int[2];
    private readonly uint[] _wh_kmodel = new uint[2]; private readonly double[] _wh_kt = { -1, -1 }, _wh_kfirst = { -1, -1 };
    private WhPush _wh_last; private bool _wh_have_last; private int _wh_miss;   // review N4: the last good push
    private double _wh_odcmd_t = -1; private int _wh_odcmd_chr = -1;           // the overdrive command last seen in the cue, and whose
    private bool _wh_hide_test;                                                // Developer, this session: hide the matched draws (N7)
    private bool _wh_line_test;                                                // Developer, this session: draw the line the overdrive hits are measured on (od-sword2)
    private int _wh_battle, _wh_bits, _wh_chr_id = -1, _wh_tune = -1; private bool _wh_in_battle, _wh_sent;
    private string _wh_note = "";
    // perf-pass: the pushed frame's note is kept as its values and formatted only when F8 > Developer shows it (wh_note_text);
    // it was a new ~250-character string (and its boxed values) every frame of a first-person battle
    private bool _wh_note_live; private int _wh_nt_id, _wh_nt_s0, _wh_nt_m0, _wh_nt_k0, _wh_nt_s1, _wh_nt_m1, _wh_nt_k1, _wh_nt_mot;
    private string wh_note_text() => _wh_note_live
        ? I($"{k_wh_title[_wh_nt_id]}: weapon #{_wh_nt_s0} model id 0x{_wh_nt_m0:X} ({_wh_nt_k0} segments), armour #{_wh_nt_s1} 0x{_wh_nt_m1:X} ({_wh_nt_k1} segments), motion 0x{_wh_nt_mot:X2}")
        : _wh_note;

    private void wh_tables() {
        if (_wh_tables_init) return;
        _wh_tables_init = true;
        for (int c = 0; c < 7; c++) { _wh_grip[c] = (float[])k_wh_seed[c].Clone(); _wh_arm[c] = (float[])k_wh_arm_seed.Clone(); }
    }
    /// <summary>settings_parse's default branch: the weapon_hands* keys and the grips. False: not ours.</summary>
    private bool wh_parse(string k, string v) {
        wh_tables();
        switch (k) {
            case "weapon_hands":        pb(k, v, ref _wh_on); return true;
            case "weapon_hands_armour": pb(k, v, ref _wh_armour); return true;
            case "weapon_hands_od":     pb(k, v, ref _wh_od); return true;
            case "weapon_hands_od_sword": pb(k, v, ref _wh_sword); return true;
            case "weapon_hands_od_tip": return true;   // od-sword: replaced by weapon_hands_od_sword (default on); an old line is read and ignored
        }
        bool wpn = k.StartsWith("weapon_grip_", StringComparison.Ordinal), arm = k.StartsWith("armour_grip_", StringComparison.Ordinal);
        if (!wpn && !arm) return false;
        int c = Array.IndexOf(k_wh_names, k[12..]);
        if (c < 0) return false;
        float[] dst = wpn ? _wh_grip[c] : _wh_arm[c];
        string[] f = v.Split(',');
        var tmp = new float[dst.Length];
        bool ok = f.Length == dst.Length;
        for (int i = 0; ok && i < dst.Length; i++) ok = float.TryParse(f[i].Trim(), System.Globalization.NumberStyles.Float, CI, out tmp[i]) && float.IsFinite(tmp[i]);
        if (!ok) { _ini_bad.Add($"{k}='{v}'"); return true; }
        for (int i = 0; i < dst.Length; i++) dst[i] = wh_clamp(i, tmp[i]);
        if (wpn && c == 0 && wh_same(dst, k_wh_seed_tidus_old)) Array.Copy(k_wh_seed[0], dst, dst.Length);   // od-sword2: the old default, not a choice
        return true;
    }
    private static bool wh_same(float[] a, float[] b) {
        if (a.Length != b.Length) return false;
        for (int i = 0; i < a.Length; i++) if (a[i] != b[i]) return false;
        return true;
    }
    /// <summary>A grip value in its slider's range: x y z -30..30 cm, the angles -180..180, the blade 0..250 cm.</summary>
    private static float wh_clamp(int i, float v) => i < 3 ? Math.Clamp(v, -30f, 30f) : i < 6 ? Math.Clamp(v, -180f, 180f) : Math.Clamp(v, 0f, 250f);
    private static string wh_join(float[] a) => string.Join(",", Array.ConvertAll(a, x => x.ToString("0.###", CI)));
    private string wh_ini_text() {
        wh_tables();
        var sb = new System.Text.StringBuilder();
        sb.Append($"weapon_hands={(_wh_on ? 1 : 0)}\nweapon_hands_armour={(_wh_armour ? 1 : 0)}\nweapon_hands_od={(_wh_od ? 1 : 0)}\nweapon_hands_od_sword={(_wh_sword ? 1 : 0)}\n");
        for (int c = 0; c < 7; c++) sb.Append($"weapon_grip_{k_wh_names[c]}={wh_join(_wh_grip[c])}\narmour_grip_{k_wh_names[c]}={wh_join(_wh_arm[c])}\n");
        return sb.ToString();
    }
    private void wh_bind(Func<string, nint> req) {
        _fn_wpnh_set = (delegate* unmanaged[Cdecl]<WhPush*, uint*, float*, int>)req("ffxvr_wpnh_set");
        _fn_wpnh_status = (delegate* unmanaged[Cdecl]<float*, int, byte*>)req("ffxvr_wpnh_status");
    }
    private void wh_unbind() { _fn_wpnh_set = null; _fn_wpnh_status = null; }

    /// <summary>= native wpnh::keys_due: walk the model's chain again when its identity differs from the keys', there are none (for a
    /// model that is there), they are 2 s old, or every frame in the identity's first second.</summary>
    private bool wh_keys_due(int h, int slot, uint model, int model_id, int battle) {
        if (slot < 0 || model == 0) return false;
        bool same = _wh_kslot[h] == slot && _wh_kmodel[h] == model && _wh_kmid[h] == model_id && _wh_kbattle[h] == battle;
        if (!same || _wh_nk[h] <= 0) return true;
        double age = _now - _wh_kt[h], fresh = _now - _wh_kfirst[h];
        return !(fresh >= 0.0 && fresh < k_wh_keys_fresh ? age <= 0.0 : age < k_wh_keys_age);
    }
    /// <summary>His running command is his overdrive (C_ODCMD; wpnh's 0x78 latch needs it: 0x78 is the game's generic skill motion):
    /// the cue holds an entry of his whose group's command list is Swordplay (Tidus) or Bushido (Auron), seen within 3 s.</summary>
    private bool wh_odcmd(int chr) {
        if (chr != 0 && chr != 2) return false;
        if (chr != _wh_odcmd_chr) { _wh_odcmd_chr = chr; _wh_odcmd_t = -1; }
        int nc = FhUtil.get_at<sbyte>(k_wh_cue_count);
        if (nc > 60) nc = 60;
        byte* cues = FhUtil.ptr_at<byte>(k_wh_cue);   // (the exe's own statics, as battle_vis.cs reads them)
        int want = chr == 0 ? k_wh_cue_tidus : k_wh_cue_auron;
        for (int k = 0; k < nc; k++) {
            byte* c = cues + k * 0x48;
            if (c[0] != chr || c[2] > 3) continue;
            if (*(ushort*)(c + 8 + c[2] * 0x10) == want) { _wh_odcmd_t = _now; break; }
        }
        return _wh_odcmd_t >= 0 && _now - _wh_odcmd_t < k_wh_odcmd_s;
    }

    /// <summary>From push_all, every frame (after carry_tick). Off, out of battle or not in first person: one push with the gates
    /// shut (native ends its battle and drops the slots). In such a battle: one guarded read of the followed character's Chr record
    /// (3.5 KB) and his two weapon records, the frame's actor-table snapshot; a chain walk only when a model's identity changes or
    /// every 2 s.</summary>
    private void wh_tick() {
        if (_fn_wpnh_set == null) return;
        wh_tables();
        if (_wh_chr == null) {
            _wh_chr = (byte*)Marshal.AllocHGlobal(k_wh_chr_len); _wh_keys = (uint*)Marshal.AllocHGlobal(2 * k_wh_keys * 12); _wh_q = (uint*)Marshal.AllocHGlobal(k_wh_keys * 16);
            _wh_seg = (byte*)Marshal.AllocHGlobal(32 * 0x6C); _wh_avoid = (float*)Marshal.AllocHGlobal(2 * k_wh_avoid * 12);
        }
        sbyte bst = FhUtil.get_at<sbyte>(0xD2A8E0);
        bool battle = bst != 0;
        if (battle && !_wh_in_battle) _wh_battle++;
        _wh_in_battle = battle;
        var p = new WhPush { bytes = sizeof(WhPush), battle = battle ? _wh_battle : 0, chr = -1 };
        p.h0.slot = -1; p.h1.slot = -1;
        if (_diag_battle || _diag_weapon) p.flags |= k_whf_log;
        if (_wh_hide_test) p.flags |= k_whf_idtest;   // (with the gates shut too: F8's state line says the test is on; second review N11)
        bool gates = battle && _wh_on && _fp_mode == 1 && _xr_on && _fn_safe_read != null;
        _wh_chr_id = -1;
        if (!gates) {
            _wh_note = !_wh_on ? "off (the setting)" : !battle ? "not in a battle" : _fp_mode != 1 ? "not first person" : !_xr_on ? "the headset is off" : "no safe read"; _wh_note_live = false;
            _wh_have_last = false;
            if (!_wh_sent && !battle) return;   // nothing to end
            _wh_bits = _fn_wpnh_set(&p, null, null); _wh_sent = battle; return;
        }
        p.flags |= k_whf_on | (_wh_armour ? k_whf_armour : 0) | (_wh_od ? k_whf_od : 0) | (_wh_sword ? k_whf_sword : 0) | (_wh_line_test ? k_whf_line : 0);
        Actor* actors = Globals.actors; Actor* snap = tbl_snap(actors);
        nint chrs = FhUtil.get_at<nint>(0xD334D4), wtab = FhUtil.get_at<nint>(0xD3446C);
        int id = _btl_follow_id >= 0 && _btl_follow_id < 7 ? _btl_follow_id : -1;
        if (id < 0 && chrs != 0 && _fp_actor_idx >= 0)   // the battle follow off: the party member the field pick is on
            for (int c = 0; c < 7 && id < 0; c++) { uint ap = 0; if (_fn_safe_read((byte*)chrs + c * 0xF90, &ap, 4) != 0 && wpn_slot(actors, (nint)ap) == _fp_actor_idx) id = c; }
        if (id < 0 || chrs == 0 || wtab == 0 || snap == null || _fn_safe_read((byte*)chrs + id * 0xF90, _wh_chr, k_wh_chr_len) == 0) {
            _wh_note = id < 0 ? "no party member followed" : "the Chr record, the weapon records or the actor table did not read"; _wh_note_live = false;
            if (_wh_have_last && _wh_miss < k_wh_keep && _wh_last.battle == p.battle) {   // a frame or three: the last good push again (review N4)
                _wh_miss++; WhPush q = _wh_last; q.flags = p.flags;   // (the keys and the avoid lists are still that push's)
                _wh_bits = _fn_wpnh_set(&q, _wh_keys, _wh_avoid); _wh_sent = true; return;
            }
            _wh_have_last = false;
            _wh_bits = _fn_wpnh_set(&p, null, null); _wh_sent = true; return;
        }
        _wh_chr_id = id;
        byte* c0 = _wh_chr; uint owner = *(uint*)c0;
        p.chr = id; p.motion = c0[0x3F0]; p.idle = c0[0x3F1];
        p.cflags = (c0[0x4B5] != 0 ? k_whc_rides : 0) | (c0[0x4B6] != 0 ? k_whc_off0 : 0) | (c0[0x4B7] != 0 ? k_whc_off1 : 0)
                 | (c0[0xDCC] != 0 ? k_whc_dead : 0) | (c0[0xDCE] != 0 ? k_whc_stone : 0) | (_btg_state == 2 ? k_whc_tag : 0)
                 | (_wh_od && wh_odcmd(id) ? k_whc_odcmd : 0);
        int os = wpn_slot(actors, (nint)owner);
        if (os >= 0) { Vector3 r = *(Vector3*)((byte*)(snap + os) + 0x200); p.root[0] = -r.X; p.root[1] = -r.Y; p.root[2] = r.Z; }
        else { p.root[0] = float.NaN; p.root[1] = float.NaN; p.root[2] = float.NaN; }
        wh_hand(&p.h0, 0, wtab, id, owner, actors, snap, p.battle);
        wh_hand(&p.h1, 1, wtab, id, owner, actors, snap, p.battle);
        _wh_bits = _fn_wpnh_set(&p, _wh_keys, _wh_avoid); _wh_sent = true;
        _wh_last = p; _wh_have_last = true; _wh_miss = 0;
        _wh_nt_id = id; _wh_nt_s0 = p.h0.slot; _wh_nt_m0 = p.h0.model_id; _wh_nt_k0 = _wh_nk[0]; _wh_nt_s1 = p.h1.slot; _wh_nt_m1 = p.h1.model_id; _wh_nt_k1 = _wh_nk[1]; _wh_nt_mot = p.motion;
        _wh_note_live = true;   // perf-pass: formatted only when shown (wh_note_text)
    }
    /// <summary>One hand's part of the push: the weapon record (hand 0: chr, hand 1: chr + 0x1F), its actor from the snapshot, the
    /// keys (walked when due), the other shown actors of its model, the grip.</summary>
    private void wh_hand(WhHand* o, int h, nint wtab, int id, uint owner, Actor* actors, Actor* snap, int battle) {
        float[] g = h == 0 ? _wh_grip[id] : _wh_arm[id];
        for (int i = 0; i < 7; i++) o->grip[i] = i < g.Length ? g[i] : 0f;
        o->slot = -1;
        uint* rec = stackalloc uint[2];
        if (_fn_safe_read((byte*)wtab + (id + 0x1F * h) * 0x390, rec, 8) == 0) return;
        int slot = wpn_slot(actors, (nint)rec[0]);
        if (slot < 0) return;
        byte* w = (byte*)(snap + slot);
        o->slot = slot; o->model = *(uint*)(w + 0x830); o->model_id = (int)rec[1]; o->hide = w[0x180]; o->alpha = *(float*)(w + 0x354);
        o->attached = *(uint*)(w + 0x19C) == owner && owner != 0 ? 1 : 0;
        Vector3 r = *(Vector3*)(w + 0x200); o->root[0] = -r.X; o->root[1] = -r.Y; o->root[2] = r.Z;   // render space negates X and Y
        if (wh_keys_due(h, slot, o->model, o->model_id, battle)) {
            bool same = _wh_kslot[h] == slot && _wh_kmodel[h] == o->model && _wh_kmid[h] == o->model_id && _wh_kbattle[h] == battle;
            if (!same) {   // a new identity: the old keys are another model's; walked every frame for its first second (keys_due)
                _wh_kslot[h] = slot; _wh_kmodel[h] = o->model; _wh_kmid[h] = o->model_id; _wh_kbattle[h] = battle; _wh_kfirst[h] = _now; _wh_nk[h] = 0;
            }
            _wh_kt[h] = _now;
            int n = 0; IbChain.Walk((nint)o->model, (uint)slot, _wh_q, ref n, k_wh_keys, _wh_seg, 32, _fn_safe_read, out bool fail);
            if (!fail && n > 0) {   // review N2: the keys are replaced only by a walk that read whole (a part must not be left behind)
                uint* k = _wh_keys + h * k_wh_keys * 3;
                for (int e = 0; e < n; e++) { k[e * 3] = _wh_q[e * 4]; k[e * 3 + 1] = _wh_q[e * 4 + 1]; k[e * 3 + 2] = _wh_q[e * 4 + 2]; }
                _wh_nk[h] = n;
            }
            else if (_wh_nk[h] > 0) _wh_kt[h] = _now - k_wh_keys_age + 0.25;   // the same model's keys kept; tried again in 0.25 s
        }
        o->nkeys = _wh_nk[h]; o->kslot = _wh_kslot[h]; o->kmodel = _wh_kmodel[h]; o->kmodel_id = _wh_kmid[h]; o->kbattle = _wh_kbattle[h];
        o->navoid = CarryPick.Others(snap, slot, new Span<float>(_wh_avoid + h * k_wh_avoid * 3, k_wh_avoid * 3));
    }

    // -- F8 ---------------------------------------------------------------------------------------------------------------------
    private const string k_wh_tip = "In a first-person battle the character you look through holds his own weapon in your right controller, at its true size, while he stands in place: when he idles, guards, casts, uses an item or takes a hit. For his attacks, moves, skills and overdrives (and Wakka's throw and Lulu's doll) the game's animation takes it back, and it returns to your hand when he is back on his spot. Each character's grip can be tuned in Developer > Weapons.";
    private const string k_wh_arm_tip = "His armour's model (the piece on his other arm) in your left controller, at the same times.";
    private const string k_wh_od_tip = "With Tidus's swing for Swordplay or Auron's strike the targets on (Overdrives tab), his real sword stays in your right hand through the overdrive's input window, held exactly as in the rest of the battle: swing your sword. That sword, from the hand out to its tip, is what swings for Swordplay and cuts Bushido's targets (a flick of the wrist counts too). The glowing blade of the right hand is not drawn (its trail follows the sword); the left hand keeps its glowing blade. The game's overdrive animation takes the sword back when the window closes.";
    /// F8 > Battle.
    private void wh_ui() {
        ImGui.SeparatorText("Weapons");
        ui_check("weapon_hands", "Weapon in your hand (first person)##wh", ref _wh_on, UiTag.None, k_wh_tip);
        if (_wh_on) {
            ui_same(); ui_check("weapon_hands_armour", "armour model in the left hand##wh", ref _wh_armour, UiTag.None, k_wh_arm_tip);
            ui_same(); ui_check("weapon_hands_od", "also in Swordplay and Bushido##wh", ref _wh_od, UiTag.None, k_wh_od_tip);
        }
    }
    private static readonly string[] k_wh_axis = { "x (right +)", "y (up +)", "z (back +)", "a (about the hand's y)", "b (about the hand's x)", "c (about the hand's z)", "blade length" };
    /// F8 > Developer > Weapons: the state, and the grips of the character you look through (or the one picked).
    private void wh_dev_ui() {
        if (!ImGui.CollapsingHeader("Weapons")) return;
        ImGui.PushID("dev_weapons");
        wh_tables();
        if (_fn_wpnh_status != null) {
            float* v = stackalloc float[12];
            byte* s = _fn_wpnh_status(v, 12);
            ImGui.TextWrapped(esc("weapon hands: " + (s != null ? Marshal.PtrToStringAnsi((nint)s) ?? "" : "")));
        }
        ui_grey(esc("managed: " + wh_note_text()));
        ui_check("weapon_hands_od_sword", "Swordplay and Bushido hits are measured on the real sword (as it is held, out to its tip)##wh", ref _wh_sword, UiTag.Dev,
                 "The sword in your right hand keeps its grip in Tidus's Swordplay and Auron's strike-the-targets windows: it is held exactly as in the rest of the battle, on or off. On (default): the swing and the strikes are measured on that sword, from the hand along its blade out to its tip (the blade length below: the tip's distance from the weapon's root). Off: the sword is still in your hand, but Tidus's swing is measured at the hand and Auron's targets are cut by the old glowing blade's line (straight out of the grip, the Overdrives tab's reach and pitch), which is not drawn under the sword (its faint trail still sweeps along that line). Practice targets keep the glowing blade (the weapon is held only in a battle).");
        ui_check("", "Show the line the hits are measured on (this session)##whln", ref _wh_line_test, UiTag.Dev,
                 "A thin pink line in a Swordplay or Bushido window, from just past the hand to the tip the hits use. It should lie along the sword's blade and end at its tip. If it leaves the sword sideways, tell the developer (the blade's direction in the model is wrong); if it only ends short of the tip or past it, set the blade length below.");
        ui_check("", "Hide the matched weapon and armour draws instead (identification test, this session)##whid", ref _wh_hide_test, UiTag.Dev,
                 "Stage 1's test: whenever the weapon would be in your hand, its draws (and the armour's) are hidden at the game's hand instead of moved. Every segment should vanish (both halves of Yuna's staff: its 1792-byte segment too); a part still drawn is one the keys did not match.");
        ImGui.TextWrapped("Grips of:"); ui_same();
        ui_radio("", "the one you look through##wht", ref _wh_tune, -1);
        for (int c = 0; c < 7; c++) { ui_same(); ui_radio("", k_wh_title[c] + "##wht", ref _wh_tune, c); }
        int t = _wh_tune >= 0 ? _wh_tune : _wh_chr_id;
        if (t < 0 || t >= 7) { ui_grey("(no character followed now: pick one)"); ImGui.PopID(); return; }
        string n = k_wh_names[t];
        ImGui.TextWrapped(I($"{k_wh_title[t]}: the weapon in the right controller (cm in the controller's grip frame, degrees about the game hand's own axes; saved in the settings as weapon_grip_{n})"));
        float[] g = _wh_grip[t];
        for (int i = 0; i < 7; i++) {
            float lo = i < 3 ? -30f : i < 6 ? -180f : 0f, hi = i < 3 ? 30f : i < 6 ? 180f : 250f;
            if (i > 0) ui_same();
            ui_slider("weapon_grip_" + n, k_wh_axis[i] + "##whw" + i.ToString(CI), ref g[i], lo, hi, i < 3 || i == 6 ? "%.1f cm" : "%.0f deg", UiTag.Dev, null, 11f * ImGui.GetFontSize());   // (em-based: review N8)
        }
        if (ImGui.SmallButton("reset to the built-in guess##whw")) _wh_grip[t] = (float[])k_wh_seed[t].Clone();
        ImGui.TextWrapped(I($"{k_wh_title[t]}: the armour model in the left controller (armour_grip_{n})"));
        float[] a = _wh_arm[t];
        for (int i = 0; i < 6; i++) {
            float lo = i < 3 ? -30f : -180f, hi = i < 3 ? 30f : 180f;
            if (i > 0) ui_same();
            ui_slider("armour_grip_" + n, k_wh_axis[i] + "##wha" + i.ToString(CI), ref a[i], lo, hi, i < 3 ? "%.1f cm" : "%.0f deg", UiTag.Dev, null, 11f * ImGui.GetFontSize());
        }
        if (ImGui.SmallButton("reset to the built-in guess##wha")) _wh_arm[t] = (float[])k_wh_arm_seed.Clone();
        ui_same(ui_w_button("write this character's grips to the log##whc"));
        if (ImGui.SmallButton("write this character's grips to the log##whc"))
            d7_log($"wpnh: grips of {k_wh_title[t]} (ini lines): weapon_grip_{n}={wh_join(_wh_grip[t])} armour_grip_{n}={wh_join(_wh_arm[t])}");
        ui_grey("The sliders save at once (weapon_grip_" + n + ", armour_grip_" + n + "). The button writes both lines to ffxvr_diag.log, to send to the developer.");
        ImGui.PopID();
    }
}
