// SPDX-License-Identifier: MIT

namespace FFXVR;

// Weapon hands (28 Nov 2026, branch weapon-hands; native ffxvr_wpnh.h, ABI 75; docs/design-notes.md "Weapon hands, stages 1, 2
// and 2b"). In a first-person battle the followed character's weapon (his weapon record of hand 0) is drawn in the right
// controller and his armour model (hand 1) in the left, at true scale, while he stands in place; the game's own animation takes
// them back for attacks, moves, skills, throws (Wakka's ball) and Lulu's doll. With Tidus's swing gesture or Auron's strike the
// targets on, the weapon stays in the hand through that overdrive's input window. The VR hands are not needed: battles have none.
// This file reads the game each frame of such a battle (one guarded read of the followed character's Chr record, his two weapon
// records, the frame's actor-table snapshot) and walks each model's index-buffer chain when its identity changes (a weapon
// change gives a new +0x830 and model id; a swap or a battle start loads the model again) or every 2 s; native runs the rule
// (wpnh::Rule) and moves the draws (carry's slots 0 and 1, F_GRIP). Nothing is written to the game.
// ini (F8 > Battle > Weapons): weapon_hands (1), weapon_hands_armour (1), weapon_hands_od (1: Swordplay and Bushido windows);
// Developer: weapon_hands_od_tip (0: the right blade's hit test at the real weapon's tip), and per character
// weapon_grip_<name>=x,y,z,a,b,c,blade and armour_grip_<name>=x,y,z,a,b,c (cm in the controller's grip frame; degrees about the
// hand bone's y, x, z: ffxvr_wpnh.h grip_matrix; blade cm), tuned in F8 > Developer > Weapons for the character you look through.
public sealed unsafe partial class FFXVRModule {

    private bool _wh_on = true, _wh_armour = true, _wh_od = true, _wh_tip;
    private static readonly string[] k_wh_names = { "tidus", "yuna", "auron", "kimahri", "wakka", "lulu", "rikku" };
    private static readonly string[] k_wh_title = { "Tidus", "Yuna", "Auron", "Kimahri", "Wakka", "Lulu", "Rikku" };
    // = ffxvr_wpnh.h k_seed / k_arm_seed (wpnh_chk pins the two tables equal)
    private static readonly float[][] k_wh_seed = {
        new[] {  1.4f,  0.0f, 0.0f,    0f,  -5f,  176f, 100f },   // Tidus
        new[] {  1.8f, -0.6f, 0.9f, -101f,  12f,  -88f,   0f },   // Yuna
        new[] {  3.5f,  0.1f, 0.0f,  -43f,  -5f, -104f, 120f },   // Auron
        new[] { -0.1f,  0.0f, 0.0f,    0f,   3f, -175f,   0f },   // Kimahri
        new[] { -6.0f,  0.0f, 0.0f,    0f,   0f,    0f,   0f },   // Wakka (a guess)
        new[] { -3.0f,  0.0f, 0.0f,    0f,   0f,    0f,   0f },   // Lulu (a guess)
        new[] {  3.5f,  0.0f, 0.0f,    0f,   0f,    0f,   0f },   // Rikku (a guess)
    };
    private static readonly float[] k_wh_arm_seed = { 0.0f, -7.5f, 13.0f, 0f, 0f, 0f };
    private readonly float[][] _wh_grip = new float[7][], _wh_arm = new float[7][];
    private bool _wh_tables_init;

    // = native wpnh::Hand / wpnh::Push (x86; 88 and 216 bytes: ffxvr_wpnh.h's static_assert; native checks bytes at every push)
    [StructLayout(LayoutKind.Sequential)] private struct WhHand {
        public int slot; public uint model; public int model_id; public int hide; public float alpha; public int attached; public fixed float root[3];
        public int nkeys; public int kslot; public uint kmodel; public int kmodel_id; public int kbattle; public int navoid; public fixed float grip[7];
    }
    [StructLayout(LayoutKind.Sequential)] private struct WhPush { public int bytes, flags, battle, chr, motion, idle, cflags; public fixed float root[3]; public WhHand h0, h1; }
    private const int k_wh_keys = 16, k_wh_avoid = 8, k_wh_chr_len = 0xDD0;
    private const int k_whf_on = 1, k_whf_armour = 2, k_whf_od = 4, k_whf_tip = 8, k_whf_log = 16;          // = wpnh::F_*
    private const int k_whc_rides = 1, k_whc_off0 = 2, k_whc_off1 = 4, k_whc_dead = 8, k_whc_stone = 16, k_whc_tag = 32;   // = wpnh::C_*
    private const double k_wh_keys_age = 2.0;   // = wpnh::k_keys_age_s

    private delegate* unmanaged[Cdecl]<WhPush*, uint*, float*, int> _fn_wpnh_set;   // ABI 75
    private delegate* unmanaged[Cdecl]<float*, int, byte*> _fn_wpnh_status;          // ABI 75
    private byte* _wh_chr; private uint* _wh_keys, _wh_q; private byte* _wh_seg; private float* _wh_avoid;   // kept for the session
    private readonly int[] _wh_nk = new int[2], _wh_kslot = { -1, -1 }, _wh_kmid = new int[2], _wh_kbattle = new int[2];
    private readonly uint[] _wh_kmodel = new uint[2]; private readonly double[] _wh_kt = { -1, -1 };
    private int _wh_battle, _wh_bits, _wh_chr_id = -1, _wh_tune = -1; private bool _wh_in_battle, _wh_sent;
    private string _wh_note = "";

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
            case "weapon_hands_od_tip": pb(k, v, ref _wh_tip); return true;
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
        return true;
    }
    /// <summary>A grip value in its slider's range: x y z -30..30 cm, the angles -180..180, the blade 0..250 cm.</summary>
    private static float wh_clamp(int i, float v) => i < 3 ? Math.Clamp(v, -30f, 30f) : i < 6 ? Math.Clamp(v, -180f, 180f) : Math.Clamp(v, 0f, 250f);
    private static string wh_join(float[] a) => string.Join(",", Array.ConvertAll(a, x => x.ToString("0.#", CI)));
    private string wh_ini_text() {
        wh_tables();
        var sb = new System.Text.StringBuilder();
        sb.Append($"weapon_hands={(_wh_on ? 1 : 0)}\nweapon_hands_armour={(_wh_armour ? 1 : 0)}\nweapon_hands_od={(_wh_od ? 1 : 0)}\nweapon_hands_od_tip={(_wh_tip ? 1 : 0)}\n");
        for (int c = 0; c < 7; c++) sb.Append($"weapon_grip_{k_wh_names[c]}={wh_join(_wh_grip[c])}\narmour_grip_{k_wh_names[c]}={wh_join(_wh_arm[c])}\n");
        return sb.ToString();
    }
    private void wh_bind(Func<string, nint> req) {
        _fn_wpnh_set = (delegate* unmanaged[Cdecl]<WhPush*, uint*, float*, int>)req("ffxvr_wpnh_set");
        _fn_wpnh_status = (delegate* unmanaged[Cdecl]<float*, int, byte*>)req("ffxvr_wpnh_status");
    }
    private void wh_unbind() { _fn_wpnh_set = null; _fn_wpnh_status = null; }

    /// <summary>= native wpnh::keys_due: walk the model's chain again when its identity differs from the keys', they are 2 s old, or
    /// there are none (for a model that is there).</summary>
    private bool wh_keys_due(int h, int slot, uint model, int model_id, int battle) {
        if (slot < 0 || model == 0) return false;
        bool same = _wh_kslot[h] == slot && _wh_kmodel[h] == model && _wh_kmid[h] == model_id && _wh_kbattle[h] == battle;
        return !same || _wh_nk[h] <= 0 || !(_now - _wh_kt[h] < k_wh_keys_age);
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
        bool gates = battle && _wh_on && _fp_mode == 1 && _xr_on && _fn_safe_read != null;
        _wh_chr_id = -1;
        if (!gates) {
            _wh_note = !_wh_on ? "off (the setting)" : !battle ? "not in a battle" : _fp_mode != 1 ? "not first person" : !_xr_on ? "the headset is off" : "no safe read";
            if (!_wh_sent && !battle) return;   // nothing to end
            _wh_bits = _fn_wpnh_set(&p, null, null); _wh_sent = battle; return;
        }
        p.flags |= k_whf_on | (_wh_armour ? k_whf_armour : 0) | (_wh_od ? k_whf_od : 0) | (_wh_tip ? k_whf_tip : 0);
        Actor* actors = Globals.actors; Actor* snap = tbl_snap(actors);
        nint chrs = FhUtil.get_at<nint>(0xD334D4), wtab = FhUtil.get_at<nint>(0xD3446C);
        int id = _btl_follow_id >= 0 && _btl_follow_id < 7 ? _btl_follow_id : -1;
        if (id < 0 && chrs != 0 && _fp_actor_idx >= 0)   // the battle follow off: the party member the field pick is on
            for (int c = 0; c < 7 && id < 0; c++) { uint ap = 0; if (_fn_safe_read((byte*)chrs + c * 0xF90, &ap, 4) != 0 && wpn_slot(actors, (nint)ap) == _fp_actor_idx) id = c; }
        if (id < 0 || chrs == 0 || wtab == 0 || snap == null || _fn_safe_read((byte*)chrs + id * 0xF90, _wh_chr, k_wh_chr_len) == 0) {
            _wh_note = id < 0 ? "no party member followed" : "the Chr record, the weapon records or the actor table did not read";
            _wh_bits = _fn_wpnh_set(&p, null, null); _wh_sent = true; return;
        }
        _wh_chr_id = id;
        byte* c0 = _wh_chr; uint owner = *(uint*)c0;
        p.chr = id; p.motion = c0[0x3F0]; p.idle = c0[0x3F1];
        p.cflags = (c0[0x4B5] != 0 ? k_whc_rides : 0) | (c0[0x4B6] != 0 ? k_whc_off0 : 0) | (c0[0x4B7] != 0 ? k_whc_off1 : 0)
                 | (c0[0xDCC] != 0 ? k_whc_dead : 0) | (c0[0xDCE] != 0 ? k_whc_stone : 0) | (_btg_state == 2 ? k_whc_tag : 0);
        int os = wpn_slot(actors, (nint)owner);
        if (os >= 0) { Vector3 r = *(Vector3*)((byte*)(snap + os) + 0x200); p.root[0] = -r.X; p.root[1] = -r.Y; p.root[2] = r.Z; }
        else { p.root[0] = float.NaN; p.root[1] = float.NaN; p.root[2] = float.NaN; }
        wh_hand(&p.h0, 0, wtab, id, owner, actors, snap, p.battle);
        wh_hand(&p.h1, 1, wtab, id, owner, actors, snap, p.battle);
        _wh_bits = _fn_wpnh_set(&p, _wh_keys, _wh_avoid); _wh_sent = true;
        _wh_note = I($"{k_wh_title[id]}: weapon #{p.h0.slot} model id 0x{p.h0.model_id:X} ({_wh_nk[0]} segments), armour #{p.h1.slot} 0x{p.h1.model_id:X} ({_wh_nk[1]} segments), motion 0x{p.motion:X2}");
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
            _wh_kslot[h] = slot; _wh_kmodel[h] = o->model; _wh_kmid[h] = o->model_id; _wh_kbattle[h] = battle; _wh_kt[h] = _now; _wh_nk[h] = 0;
            int n = 0; IbChain.Walk((nint)o->model, (uint)slot, _wh_q, ref n, k_wh_keys, _wh_seg, 32, _fn_safe_read, out bool fail);
            if (!fail && n > 0) {   // a chain that did not read whole gives no keys (a part must not be left behind): tried again next frame
                uint* k = _wh_keys + h * k_wh_keys * 3;
                for (int e = 0; e < n; e++) { k[e * 3] = _wh_q[e * 4]; k[e * 3 + 1] = _wh_q[e * 4 + 1]; k[e * 3 + 2] = _wh_q[e * 4 + 2]; }
                _wh_nk[h] = n;
            }
        }
        o->nkeys = _wh_nk[h]; o->kslot = _wh_kslot[h]; o->kmodel = _wh_kmodel[h]; o->kmodel_id = _wh_kmid[h]; o->kbattle = _wh_kbattle[h];
        o->navoid = CarryPick.Others(snap, slot, new Span<float>(_wh_avoid + h * k_wh_avoid * 3, k_wh_avoid * 3));
    }

    // -- F8 ---------------------------------------------------------------------------------------------------------------------
    private const string k_wh_tip = "In a first-person battle the character you look through holds his own weapon in your right controller, at its true size, while he stands in place: when he idles, guards, casts, uses an item or takes a hit. For his attacks, moves, skills and overdrives (and Wakka's throw and Lulu's doll) the game's animation takes it back, and it returns to your hand when he is back on his spot. Each character's grip can be tuned in Developer > Weapons.";
    private const string k_wh_arm_tip = "His armour's model (the piece on his other arm) in your left controller, at the same times.";
    private const string k_wh_od_tip = "With Tidus's swing for Swordplay or Auron's strike the targets on (Overdrives tab), his real sword stays in your right hand through the overdrive's input window, and the glowing blade of the right hand is not drawn (its trail stays). The game's overdrive animation takes it back when the window closes.";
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
        ui_grey(esc("managed: " + _wh_note));
        ui_check("weapon_hands_od_tip", "Overdrive strikes reach the real weapon's tip (its blade length below), not the 45 cm blade##wh", ref _wh_tip, UiTag.Dev,
                 "Stage 2b, optional: in Auron's strike-the-targets window (and Practice targets), the right hand's hit test uses the held weapon's blade length. Tune the grip so the blade points along the controller first.");
        ImGui.TextWrapped("Grips of:"); ui_same();
        ui_radio("", "the one you look through##wht", ref _wh_tune, -1);
        for (int c = 0; c < 7; c++) { ui_same(); ui_radio("", k_wh_title[c] + "##wht", ref _wh_tune, c); }
        int t = _wh_tune >= 0 ? _wh_tune : _wh_chr_id;
        if (t < 0 || t >= 7) { ui_grey("(no character followed now: pick one)"); ImGui.PopID(); return; }
        string n = k_wh_names[t];
        ImGui.TextWrapped(I($"{k_wh_title[t]}: the weapon in the right controller (cm in the controller's grip frame, degrees about the game hand's own axes; saved to ffxvr.ini as weapon_grip_{n})"));
        float[] g = _wh_grip[t];
        for (int i = 0; i < 7; i++) {
            float lo = i < 3 ? -30f : i < 6 ? -180f : 0f, hi = i < 3 ? 30f : i < 6 ? 180f : 250f;
            if (i > 0) ui_same();
            ui_slider("weapon_grip_" + n, k_wh_axis[i] + "##whw" + i.ToString(CI), ref g[i], lo, hi, i < 3 || i == 6 ? "%.1f cm" : "%.0f deg", UiTag.Dev, null, 140f);
        }
        if (ImGui.SmallButton("reset to the built-in guess##whw")) _wh_grip[t] = (float[])k_wh_seed[t].Clone();
        ImGui.TextWrapped(I($"{k_wh_title[t]}: the armour model in the left controller (armour_grip_{n})"));
        float[] a = _wh_arm[t];
        for (int i = 0; i < 6; i++) {
            float lo = i < 3 ? -30f : -180f, hi = i < 3 ? 30f : 180f;
            if (i > 0) ui_same();
            ui_slider("armour_grip_" + n, k_wh_axis[i] + "##wha" + i.ToString(CI), ref a[i], lo, hi, i < 3 ? "%.1f cm" : "%.0f deg", UiTag.Dev, null, 140f);
        }
        if (ImGui.SmallButton("reset to the built-in guess##wha")) _wh_arm[t] = (float[])k_wh_arm_seed.Clone();
        ui_same(ui_w_button("write this character's grips to the log##whc"));
        if (ImGui.SmallButton("write this character's grips to the log##whc"))
            d7_log($"wpnh: grips of {k_wh_title[t]} (ini lines): weapon_grip_{n}={wh_join(_wh_grip[t])} armour_grip_{n}={wh_join(_wh_arm[t])}");
        ui_grey("The sliders save to ffxvr.ini at once (weapon_grip_" + n + ", armour_grip_" + n + "). The button writes both lines to ffxvr_diag.log, to send to the developer.");
        ImGui.PopID();
    }
}
