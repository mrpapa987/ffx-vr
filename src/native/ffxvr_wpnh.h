// SPDX-License-Identifier: MIT
#pragma once
// ffxvr_wpnh.h -- weapon hands (28 Nov 2026, branch weapon-hands; ABI 75): in a first-person battle the followed character's
// weapon (his weapon record of hand 0) is drawn in the right controller and his armour model (hand 1) in the left, at true scale,
// while he stands in place; the game's own animation takes them back for attacks, moves, skills, throws and Lulu's doll. Pure:
// no Windows, no D3D; the glue is ffxvr_wpnh_set in ffxvr_native.cpp (the draws are moved by carry, ffxvr_carry.h, slots 0 and 1,
// with the F_GRIP target: the controller's grip pose, latched at every tick with the VR hands on or off), managed
// weapon_hands.cs reads the game.
// Unit-tested in scratch (wpnh_chk/wpnh_test.cpp); the overdrive hold also in tests/odsword (run.sh). The evidence: docs/design-notes.md "Weapon hands, stages 1, 2 and 2b" (the
// owner's logs of 28 Nov: the third-person one and the first-person one).
//
// The held rule (each frame; HELD only when all hold, else the game's own draw):
//   1. the setting on, a battle, first person, a party member followed (chr 0..6), not during a battle tag's hold;
//   2. his hand-0 weapon actor exists, rides his actor (+0x19C), rides the hand (Chr+0x4B5) and is not thrown (Chr+0x4B6), with
//      a model (+0x830 not 0) and keys built from that model in this battle;
//   3. it is shown: hide +0x180 == 0 and alpha +0x354 > 0 (a fade is drawn in the hand with the game's alpha);
//   4. the battle motion (Chr+0x3F0, wpn::phase) is idle, weak, guard, magic, item or hurt;
//   5. his drawn root is within k_home_units (3) of his home spot: his root at his last idle frame (reset on a new followed
//      character or battle). In the logs in-place flinches and hits were at 2.3 units or less, dodges (0x80..0x82) at 3.7 to 5.6
//      (let go: the game's sidestep), a swap's arrival (0x82 after a run) about 9.5; an avoid motion straight after a move is the
//      arrival, never held (W_ARRIVE).
//   Not dead or stone. Everything else (attack 0x52 / 0x58..0x5D, move, skill, special, win, dead, sleep, none) is the game's.
//   A weapon change (the Weapon command: Defend's guard motions with the weapon fading to alpha 0, +0x830 0 for a block, then the
//   new model with new keys) keeps the weight while he guards with the same weapon actor, for at most k_change_s: nothing is drawn
//   at alpha 0, and the new model comes up in the hand once its keys are built (Out::keys says when a hand's keys may be used).
// The overdrive windows (stage 2b, F_OD): with Tidus's Swordplay swing gesture or Auron's strike the targets on, a latch holds the
// weapon whatever the motion, drawn with the same tuned grip as in the rest of the battle (od-sword2, 19 Dec 2026: nothing turns it). It starts on an edge: his motion 0x78 beginning while his command is his overdrive (C_ODCMD: the
// running command's cue holds Swordplay 0x3119 or Bushido 0x311B; 0x78 is the game's generic MOT_SKILL_00, so other skills start
// with it too), or his od state word going from 0 to 1 or more. It ends when the window closes (the word back to 0 after it was 1
// or more), on an attack or a move, when his root leaves home before any window opened (rule 5 holds until then; Auron's Bushido
// stance 0xB0 starts 1.5 s before the window with his root at home, Spiral Cut's lead-in is in place), or after k_od_wait_s with
// no window. Inside the window rule 5 is not used.
// The blend: k_take_frames frames in a row of HELD put the target at 1 (in the hand), any frame without it at 0; the weight moves
// toward the target in k_blend_s (k_blend_auron_od_s for Auron's hand-back at his Bushido window's end). A hard reason (rules 1-3,
// a new followed character, stale keys, dead) drops the weight to 0 at once: the game's draw that frame.
#include <cmath>
#include <cstdint>
#include <cstring>

#include "ffxvr_weapon.h"   // wpn::phase: the battle motion classes

namespace wpnh {

constexpr int   k_chr_n = 7;                  // the party: Tidus, Yuna, Auron, Kimahri, Wakka, Lulu, Rikku (chr 0..6)
constexpr int   k_keys = 16;                  // = carry::k_keys (segments of one model)
constexpr int   k_avoid = 8;                  // other shown actors of a model, per hand
constexpr float k_home_units = 3.f;           // rule 5
constexpr int   k_take_frames = 4;
constexpr float k_blend_s = 0.15f, k_blend_auron_od_s = 0.35f;
constexpr double k_od_wait_s = 4.0;           // 0x78 to the window: 1.4 s (Tidus) and 2.0 s (Auron) in the log
constexpr float k_tol = 8.f;                  // carry F_NEAR: units between an upload's world translation and the root read at Present
constexpr double k_keys_age_s = 2.0;          // managed walks a model's chain again after this, as carry.cs does
constexpr double k_keys_fresh_s = 1.0;        // ... and every frame for this long after a new identity (segments whose GPU buffers come late)
constexpr double k_change_s = 2.0;            // a weapon change's hold (the log: about 1 s from 0x28 to the new model's idle)
constexpr int   k_od_keep = 3;                // frames an od read may fail before the word counts as 0 (OdKeep)

// -- the push (managed weapon_hands.cs WhPush; x86, 4-byte fields; native checks bytes) ------------------------------------------
enum : int32_t { F_ON = 1, F_ARMOUR = 2, F_OD = 4, F_SWORD = 8, F_LOG = 16, F_IDTEST = 32, F_LINE = 64 };   // F_IDTEST: hide the matched draws instead (carry::F_HIDE; Developer);
                                                                                                // F_SWORD (od-sword; was F_TIP): in the overdrive hold the hits are measured on the sword as drawn (ffxvr_odsword.h; od-sword2:
                                                                                                // the sword itself is never turned); F_LINE (od-sword2; Developer, a session): the measured line is drawn as a thin line
enum : int32_t { C_RIDES = 1, C_OFF0 = 2, C_OFF1 = 4, C_DEAD = 8, C_STONE = 16, C_TAG = 32, C_ODCMD = 64 };   // C_ODCMD: his running command is his overdrive
struct Hand {
    int32_t  slot;                 // the actor's table slot (-1: no actor)
    uint32_t model;                // its +0x830 (0: released or loading)
    int32_t  model_id;             // the weapon record's +0x04 (0x4xxx)
    int32_t  hide;                 // +0x180
    float    alpha;                // +0x354
    int32_t  attached;             // +0x19C is the followed actor
    float    root[3];              // its drawn root +0x200, render space
    int32_t  nkeys;                // keys sent for it (0..k_keys)
    int32_t  kslot; uint32_t kmodel; int32_t kmodel_id; int32_t kbattle;   // what those keys were built from
    int32_t  navoid;               // other shown actors of its model (0..k_avoid; their roots in the avoid array)
    float    grip[7];              // x y z (cm, the grip frame), a b c (deg; grip_matrix), blade (cm; the weapon's tip from its root, F_SWORD)
};
struct Push {
    int32_t bytes;
    int32_t flags;                 // F_*
    int32_t battle;                // managed's battle number (0: not in a battle)
    int32_t chr;                   // the followed chr 0..6, -1 none (or the gates are shut)
    int32_t motion, idle;          // Chr+0x3F0, +0x3F1
    int32_t cflags;                // C_*
    float   root[3];               // the followed actor's drawn root, render space
    Hand    h[2];                  // 0 the weapon (right controller), 1 the armour model (left controller)
};
static_assert(sizeof(Hand) == 88 && sizeof(Push) == 216, "the layout shared with weapon_hands.cs");

// -- the grips --------------------------------------------------------------------------------------------------------------------
// The weapon's root frame in the controller's grip frame (OpenXR grip: -Z along the fist, +Y up, +X to the right of the hand):
// R = M . Ry(a) . Rx(b) . Rz(c), t = (x, y, z) / 100 m. M is the game's hand bone frame in the grip frame, one guess for every
// skeleton (the five dumped share their finger layout: two finger roots at hand-local -z spread along y, the thumb's at -x, +z):
// x_h -> +X, y_h -> +Z, z_h -> -Y. The angles are about the hand bone's own y, x, z, so a weapon authored at the hand's joint
// keeps a, b, c near the game's own joint angles (the seeds: wpnh_chk/seeds.py from the logs) and away from the Euler poles.
constexpr float k_deg = 0.017453292519943295f;
inline void grip_matrix(const float* g, float* m) {
    const float a = g[3] * k_deg, b = g[4] * k_deg, c = g[5] * k_deg;
    const float ca = std::cos(a), sa = std::sin(a), cb = std::cos(b), sb = std::sin(b), cc = std::cos(c), sc = std::sin(c);
    // E = Ry(a) Rx(b) Rz(c)
    const float E[9] = { ca * cc + sa * sb * sc, -ca * sc + sa * sb * cc, sa * cb,
                         cb * sc,                 cb * cc,                -sb,
                         -sa * cc + ca * sb * sc, sa * sc + ca * sb * cc, ca * cb };
    // M: rows (1 0 0), (0 0 -1), (0 1 0) -> R = M E: row 0 = E row 0, row 1 = -E row 2, row 2 = E row 1
    for (int c2 = 0; c2 < 3; ++c2) { m[0 * 4 + c2] = E[0 * 3 + c2]; m[1 * 4 + c2] = -E[2 * 3 + c2]; m[2 * 4 + c2] = E[1 * 3 + c2]; }
    m[3] = g[0] * 0.01f; m[7] = g[1] * 0.01f; m[11] = g[2] * 0.01f;
}
/// The seeds (the per-character table; managed weapon_hands.cs k_wh_seed / k_wh_arm_seed hold the same numbers, wpnh_chk pins it).
/// Weapon: x y z a b c blade. Tidus, Yuna, Auron, Kimahri from their idle bone dumps (seeds.py); Wakka's ball moved to the palm
/// side (his joint holds it 12 cm off the hand); Lulu's doll and Rikku's weapon have no dump: guesses. Armour: one guess for all,
/// 13 cm behind the controller and 7.5 cm down (the forearm), the hand bone's frame.
/// od-sword2 (19 Dec 2026): Tidus's c was 176, his weapon BONE's angle. His sword's draws use a frame a quarter turn about z from
/// that bone (the owner's 19 Dec log: the draw's x, y, z lie on the bone's +y, -x, +z in every dump; Auron's sword is drawn in its
/// bone's own frame), and the grip places the draw's frame: c is 176 + 90 = 266 = -94. With it the game's own hold puts the model's
/// +x along the fist, as Auron's seed does (ffxvr_odsword.h k_model). Yuna's and Kimahri's seeds are their bones' too and were not
/// checked against their draws (no log of them followed since): they have no overdrive sword, and the owner tunes by eye.
constexpr float k_seed[k_chr_n][7] = {
    {  1.4f,  0.0f, 0.0f,    0.f,  -5.f,  -94.f, 100.f },   // Tidus
    {  1.8f, -0.6f, 0.9f, -101.f,  12.f,  -88.f,   0.f },   // Yuna
    {  3.5f,  0.1f, 0.0f,  -43.f,  -5.f, -104.f, 120.f },   // Auron
    { -0.1f,  0.0f, 0.0f,    0.f,   3.f, -175.f,   0.f },   // Kimahri
    { -6.0f,  0.0f, 0.0f,    0.f,   0.f,    0.f,   0.f },   // Wakka (a guess: the ball in front of the palm)
    { -3.0f,  0.0f, 0.0f,    0.f,   0.f,    0.f,   0.f },   // Lulu (a guess)
    {  3.5f,  0.0f, 0.0f,    0.f,   0.f,    0.f,   0.f },   // Rikku (a guess)
};
constexpr float k_arm_seed[6] = { 0.0f, -7.5f, 13.0f, 0.f, 0.f, 0.f };

// -- the keys -----------------------------------------------------------------------------------------------------------------------
/// What a hand's keys are built from. A weapon change keeps the actor and gives a new +0x830 and model id (+0x830 is 0 for a
/// block between); a swap or a battle start loads the model again (new index buffers under a new +0x830): any field differs ->
/// the keys are stale.
struct Sig { int32_t slot = -1; uint32_t model = 0; int32_t model_id = 0; int32_t battle = 0; };
inline bool same(const Sig& a, const Sig& b) { return a.slot == b.slot && a.model == b.model && a.model_id == b.model_id && a.battle == b.battle; }
inline Sig cur_sig(const Hand& h, int32_t battle) { Sig s; s.slot = h.slot; s.model = h.model; s.model_id = h.model_id; s.battle = battle; return s; }
inline Sig key_sig(const Hand& h) { Sig s; s.slot = h.kslot; s.model = h.kmodel; s.model_id = h.kmodel_id; s.battle = h.kbattle; return s; }
/// managed's trigger (weapon_hands.cs wh_keys_due mirrors it): walk the model's chain again when the current identity differs
/// from the keys', there are none (a model that is there), they are k_keys_age_s old, or the identity is younger than
/// k_keys_fresh_s (fresh_s: since it was first walked; a fresh model's segments may get their GPU buffers a few frames late).
/// A walk that does not read whole keeps the old keys when the identity is the same (managed replaces them only on success).
inline bool keys_due(const Sig& cur, const Sig& built, int nkeys, double age_s, double fresh_s) {
    if (cur.slot < 0 || cur.model == 0) return false;
    if (!same(cur, built) || nkeys <= 0) return true;
    return !(fresh_s >= 0.0 && fresh_s < k_keys_fresh_s ? age_s <= 0.0 : age_s < k_keys_age_s);
}
/// The keys may be used this frame: built from this very model in this battle, and some.
inline bool keys_ok(const Hand& h, int32_t battle) { return h.nkeys > 0 && h.model != 0 && same(cur_sig(h, battle), key_sig(h)); }

// -- the rule -----------------------------------------------------------------------------------------------------------------------
enum Why : int {
    W_NONE = 0, W_OFF, W_NO_CHR, W_TAG, W_NO_WEAPON, W_DETACHED, W_THROWN, W_HIDDEN, W_KEYS, W_DEAD,
    W_ATTACK, W_MOVE, W_SKILL, W_SPECIAL, W_WIN, W_OTHER, W_AWAY, W_NO_HOME, W_CHR, W_OD_END, W_OD_WAIT, W_ARRIVE, W_N
};
static const char* const k_why[W_N] = {
    "held", "off (the setting or the gates)", "no party member followed", "a battle tag's hold", "no weapon actor", "the weapon does not ride him",
    "thrown (off the hand)", "hidden or faded out", "no keys for this model yet", "dead or stone",
    "an attack", "a move", "a skill", "a special or overdrive", "the victory pose", "another motion", "moved off his spot",
    "no home spot yet (not idle since he was followed)", "a new followed character", "the overdrive window ended", "no overdrive window opened",
    "the arrival after a run (an avoid motion straight after a move)"
};
inline const char* why_name(int w) { return w >= 0 && w < W_N ? k_why[w] : "?"; }
/// The motion's reason (rule 4): W_NONE for the classes that may hold.
inline int class_why(int motion) {
    switch (wpn::phase(motion)) {
        case wpn::PH_IDLE: case wpn::PH_WEAK: case wpn::PH_GUARD: case wpn::PH_MAGIC: case wpn::PH_ITEM: case wpn::PH_HURT: return W_NONE;
        case wpn::PH_ATTACK: return W_ATTACK;
        case wpn::PH_MOVE: return W_MOVE;
        case wpn::PH_SKILL: return W_SKILL;
        case wpn::PH_SPECIAL: return W_SPECIAL;
        case wpn::PH_WIN: return W_WIN;
        case wpn::PH_DEAD: return W_DEAD;
        default: return W_OTHER;
    }
}
inline bool hard(int w) { return w >= W_OFF && w <= W_DEAD; }   // the game's draw at once, no blend
/// The od word as the latch reads it: the last good read's for up to k_od_keep failed reads in a row, then 0 (od_frame's read can
/// fail for a frame; one such frame mid-window must not read as the window's end).
struct OdKeep {
    int word = 0, miss = 0;
    int step(bool ok, int w) { if (ok) { word = w; miss = 0; return w; } if (miss < k_od_keep) { miss++; return word; } word = 0; return 0; }
};
inline float dist3(const float* a, const float* b) { const float x = a[0] - b[0], y = a[1] - b[1], z = a[2] - b[2]; return std::sqrt(x * x + y * y + z * z); }
inline bool finite3(const float* v) { return std::isfinite(v[0]) && std::isfinite(v[1]) && std::isfinite(v[2]); }

/// Per battle (the wpnh: line).
struct Sum {
    uint32_t frames = 0, frames_held = 0, takes = 0, od_windows = 0;   // od_windows: the latch's holds in which a window opened
    double   held_s = 0.0;
    uint32_t back[W_N] = {};       // hand-backs (the weight leaving 1 or a take broken off) by reason
    uint32_t rebuilds[2] = {};     // new key sets seen (per hand)
    uint32_t armour_frames = 0;    // frames with the armour model moved (weight > 0)
};
struct Out {
    float w[2] = { 0.f, 0.f };     // the blend weight per hand (0 the game's draw, 1 in the controller)
    bool  keys[2] = { false, false };   // the hand's keys may be used this frame (built from its model in this battle)
    int   why = W_OFF;             // this frame's reason (W_NONE: held)
    bool  latched = false;         // an overdrive window's hold
    bool  ended = false;           // a battle ended with this push: `last` is its summary
    int   last_battle = 0; Sum last;
};
struct Rule {
    int battle = 0, chr = -1;
    bool have_home = false; float home[3] = { 0.f, 0.f, 0.f };
    bool latch = false, saw_window = false; double latch_t0 = 0.0;
    int prev_motion = -1, prev_od = 0;   // the latch starts on an edge only: 0x78 begun, or the window opening
    int prev_cls = W_NONE;               // the last frame's class reason that was not an avoid motion (W_ARRIVE)
    int held_slot = -1; double change_t0 = -1.0;   // the weapon actor last held; a weapon change's start
    int take = 0; float target = 0.f, w = 0.f, rate_s = k_blend_s;
    bool have_t = false; double t_last = 0.0;
    Sig built[2];
    Sum sum;
    /// od_word: the followed character's own od state word (Tidus's for chr 0, Auron's for chr 2; 0 otherwise or not read);
    /// od_gest: that character's weapon gesture is on (Tidus's swing, Auron's strike the targets).
    Out step(const Push& p, double t, int od_word, bool od_gest) {
        Out o;
        const double dt = have_t ? ((t - t_last) > 0.0 && (t - t_last) < 0.25 ? t - t_last : 0.0) : 0.0;
        have_t = true; t_last = t;
        if (p.battle != battle) {
            if (battle != 0) { o.ended = true; o.last_battle = battle; o.last = sum; }
            battle = p.battle; sum = Sum{}; chr = -1; have_home = false; latch = false; take = 0; target = 0.f; w = 0.f;
            built[0] = built[1] = Sig{};
        }
        if (battle == 0) { o.why = W_OFF; return o; }
        sum.frames++;
        for (int h = 0; h < 2; ++h) {   // new key sets
            const Sig k = key_sig(p.h[h]);
            if (p.h[h].nkeys > 0 && k.model != 0 && !same(k, built[h])) { built[h] = k; sum.rebuilds[h]++; }
        }
        // the followed character
        int why = W_NONE;
        const bool on = (p.flags & F_ON) != 0;
        if (!on) why = W_OFF;
        else if (p.chr < 0 || p.chr >= k_chr_n) why = W_NO_CHR;
        const bool chr_new = p.chr != chr;
        if (chr_new) {
            if (w > 0.f || target > 0.f) sum.back[W_CHR]++;
            chr = p.chr; have_home = false; latch = false; take = 0; target = 0.f; w = 0.f; prev_motion = -1; prev_od = 0; prev_cls = W_NONE; held_slot = -1; change_t0 = -1.0;
        }
        const Hand& wh = p.h[0];
        const int cls = class_why(p.motion);
        if (why == W_NONE) {
            if ((p.cflags & C_TAG) != 0) why = W_TAG;
            else if (wh.slot < 0 || wh.model == 0) why = W_NO_WEAPON;
            else if (!wh.attached || (p.cflags & C_RIDES) == 0) why = W_DETACHED;
            else if ((p.cflags & C_OFF0) != 0) why = W_THROWN;
            else if (wh.hide != 0 || !(wh.alpha > 0.f)) why = W_HIDDEN;
            else if (!keys_ok(wh, battle)) why = W_KEYS;
            else if ((p.cflags & (C_DEAD | C_STONE)) != 0) why = W_DEAD;
        }
        // a weapon change while he holds it: the same actor, guard motions, a fade, a model swap, new keys (at most k_change_s)
        const int ph0 = wpn::phase(p.motion);
        bool change = false;
        if ((why == W_HIDDEN || why == W_NO_WEAPON || why == W_KEYS) && ph0 == wpn::PH_GUARD && target > 0.f && wh.slot >= 0 && wh.slot == held_slot
            && (p.cflags & (C_DEAD | C_STONE | C_TAG | C_OFF0)) == 0 && wh.attached) {
            if (change_t0 < 0.0) change_t0 = t;
            if (t - change_t0 <= k_change_s) { change = true; why = W_NONE; }
        }
        if (!change) change_t0 = -1.0;
        // the home spot: his root at an idle frame
        const int ph = wpn::phase(p.motion);
        if (on && finite3(p.root) && (ph == wpn::PH_IDLE || ph == wpn::PH_WEAK) && !latch) { have_home = true; memcpy(home, p.root, sizeof(home)); }
        // the overdrive latch (stage 2b)
        const bool od_on = on && (p.flags & F_OD) != 0 && od_gest && (p.chr == 0 || p.chr == 2);
        int od_end = W_NONE;
        if (!od_on) latch = false;
        else {
            const bool edge = (p.motion == 0x78 && prev_motion != 0x78 && (p.cflags & C_ODCMD) != 0) || (od_word >= 1 && prev_od == 0);
            if (!latch && edge && cls != W_ATTACK && cls != W_MOVE) { latch = true; saw_window = false; latch_t0 = t; }
            if (latch) {
                // od-sword2: a window is counted when it opens under the latch, whether the weapon was taken before the latch (the
                // usual case: he stood idle with it in the hand) or during it. It was counted only for a take begun under the
                // latch, so the 19 Dec log said "0 overdrive windows" for a Swordplay and a Bushido that were both held.
                if (od_word >= 1 && !saw_window) { saw_window = true; sum.od_windows++; }
                if (saw_window && od_word == 0) od_end = W_OD_END;
                else if (cls == W_ATTACK || cls == W_MOVE) od_end = cls;
                else if (!saw_window && !(t - latch_t0 <= k_od_wait_s)) od_end = W_OD_WAIT;
                else if (!saw_window && (!have_home || !finite3(p.root) || !(dist3(p.root, home) <= k_home_units))) od_end = have_home ? W_AWAY : W_NO_HOME;   // rule 5 until a window
                if (od_end != W_NONE) latch = false;
            }
        }
        prev_motion = p.motion; prev_od = od_word;
        const bool avoid = p.motion >= 0x80 && p.motion <= 0x82;
        if (why == W_NONE && !change) {
            if (latch) { /* held whatever the motion */ }
            else if (od_end != W_NONE) why = od_end;
            else if (cls != W_NONE) why = cls;
            else if (avoid && prev_cls == W_MOVE) why = W_ARRIVE;   // a swap's arrival (0x82 after the run in): never held
            else if (!have_home) why = W_NO_HOME;
            else if (!finite3(p.root) || !(dist3(p.root, home) <= k_home_units)) why = W_AWAY;
        }
        if (!avoid) prev_cls = cls;
        if (chr_new && why == W_NONE) why = W_CHR;   // (the new character's first frame says so)
        // the target and the weight
        const bool want = why == W_NONE;
        take = want ? (take < 1000000 ? take + 1 : take) : 0;
        const float tgt = want && (take >= k_take_frames || target > 0.f) ? 1.f : 0.f;
        if (tgt == 1.f && target == 0.f) sum.takes++;
        if (tgt == 0.f && target == 1.f) {
            sum.back[why]++;
            rate_s = (why == W_OD_END && chr == 2) ? k_blend_auron_od_s : k_blend_s;   // Auron's hand-back at his Bushido window's end
        }
        if (tgt == 1.f) rate_s = k_blend_s;
        target = tgt;
        if (hard(why) || chr_new) w = 0.f;
        else if (dt > 0.0) {
            const float step = static_cast<float>(dt) / (rate_s > 1e-3f ? rate_s : 1e-3f);
            w = target > w ? (w + step < target ? w + step : target) : (w - step > target ? w - step : target);
        }
        if (w >= 1.f) { sum.frames_held++; sum.held_s += dt; }
        if (why == W_NONE && !change && w > 0.f) held_slot = wh.slot;
        // the armour follows the weapon's weight when it is usable itself
        const Hand& ah = p.h[1];
        const bool arm_ok = (p.flags & F_ARMOUR) != 0 && ah.slot >= 0 && ah.model != 0 && ah.attached && ah.hide == 0 && ah.alpha > 0.f
                            && (p.cflags & C_OFF1) == 0 && keys_ok(ah, battle);
        o.w[0] = w; o.w[1] = arm_ok ? w : 0.f;
        o.keys[0] = keys_ok(wh, battle); o.keys[1] = arm_ok;
        if (o.w[1] > 0.f) sum.armour_frames++;
        o.why = why; o.latched = latch;
        return o;
    }
};

}  // namespace wpnh
