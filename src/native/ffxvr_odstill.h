// SPDX-License-Identifier: MIT
// ffxvr_odstill.h -- Auron's Bushido: the game's still picture replaced by the live scene (od-sword2 round 5, 19 Dec 2026).
// Pure: no Windows, no D3D, no logging, no allocation. Textures are keys here (pointers never dereferenced).
//
// What the game does (the owner's frame censuses of 19 Dec, two sessions; docs/design-notes.md "What happened for Auron"): while
// Bushido's input window is up the game still draws the whole 3D scene every frame, resolves it, and then throws it away: it binds
// the scene target without depth, clears it, and draws ONE full-screen quad whose texture is a stored picture of an earlier frame
// (a freeze frame; the rest of the post chain and a dimming quad follow as in any frame). Tidus's Swordplay has no such step. In
// the headset that picture is the eye image: the sword carry moves to the hand in the live scene, which nobody sees, and the picture
// shows it where it was when the picture was taken. Only what the mod draws afterwards (targets, trail) moved.
//
// The fix: just before that one draw, the scene as resolved a moment ago is copied into the game's picture (and the eye-2 twin of
// the one into the eye-2 twin of the other). The game's own draw, shader and dimming then show the live scene in both eyes. The
// game's bindings and the eye-2 replay are not touched. When the window ends the picture holds the last live frame, so a still
// the game goes on showing is a still of that moment, not a jump back to the old one.
//
// Recognising the draw (judge), every condition from what the D3D hooks see, nothing read from the game:
//   the gate     the setting (ini od_bushido_live), a battle, the headset's 3D view, the overdrive gestures with Auron's on, and
//                Auron's state 1-10 as the last Presents read it (State);
//   the output   one target, no depth, and it is this frame's scene target (the one the scene pass drew into: at least
//                k_scene_draws draws with depth), outside the overlay phase;
//   the order    the scene target was resolved, then its colour was cleared, and NO draw came between that resolve and this one:
//                the resolve's destination is the live scene exactly as the game is about to throw it away;
//   the input    pixel shader slot 0 is a single-sample texture of the target's size that holds a rendered image (it can be a
//                render target, or the mod twinned it when a rendered image was copied into it), that is not the resolve's
//                destination, and that NOTHING wrote this frame: no draw into it, no clear, no resolve, no copy the hooks saw.
// Why the ordinary post passes cannot match (each census frame has 5 to 7 single draws into the scene target without depth;
// tests/odsword replays the frames): the post chain's five sample one of this frame's own post textures, drawn into earlier in
// the same frame, and 1 to 12 draws lie between the scene's resolve and each of them (one, the bloom's, is not cleared first
// either and its texture is half size). The dimming quad of an overdrive window comes straight after a resolve but without a
// clear, and its texture is not a rendered image. So each fails two conditions at least. A full-size rendered image that nothing
// wrote this frame, drawn over the cleared scene target, is a freeze frame by definition; the gate keeps the rule to Auron's window.
//
// Not known (one frame of state 4 per session was captured): in which of the states 1-10 the game shows the still, and how the
// picture is taken (a draw into it or a copy). Neither matters to the rule: it acts on the frames that have the step, and the
// window's log line counts them by state (Stats, line). A frame in which the game itself writes the picture is left alone.
#pragma once
#include <cstdarg>
#include <cstddef>
#include <cstdint>
#include <cstdio>

namespace odst {

constexpr int k_state_lo = 1, k_state_hi = 10;   // Auron's states of a Bushido window (ffxvr_odbar.h odb::active)
constexpr uint32_t k_keep = 3;                   // Presents a read state is kept when the next reads fail (then 0: no window)
constexpr uint32_t k_scene_draws = 60;           // draws with depth that make a target "the scene target, after its pass" (as the scene snapshot's rule)

/// Auron's state for the render thread's hooks, from the Presents' reads: a fresh read is taken as it is; without one the last
/// state stays for k_keep Presents (a failed read in the window must not show the old picture for a frame), then it is 0.
struct State {
    int word = 0; uint32_t stale = 0;
    int step(bool fresh, int auron) {
        if (fresh) { word = auron; stale = 0; }
        else if (word != 0 && ++stale > k_keep) { word = 0; stale = 0; }
        return word;
    }
};
inline bool in_window(int word) { return word >= k_state_lo && word <= k_state_hi; }
/// The Present's gate for the coming frame. gestures: the overdrive gestures on with Auron's (either scheme): the mod handles Bushido.
inline bool gate(bool setting, bool battle, bool view, bool gestures, int word) { return setting && battle && view && gestures && in_window(word); }
/// The log line's state groups: 0 states 1-2 (the intro), 1 state 3, 2 state 4 (the inputs), 3 states 5-10 (after them).
inline int bucket(int word) { return word <= 2 ? 0 : word == 3 ? 1 : word == 4 ? 2 : 3; }

/// One frame as the hooks saw it so far (render thread; begin() at each Present): the textures something wrote, and the scene
/// target's last resolve.
constexpr int k_wrote_max = 48;   // a battle frame writes about 20 textures
struct Track {
    const void* live = nullptr;   // the texture the scene target was last resolved into this frame
    int live_draw = -1;           // the frame's draw count at that resolve
    bool cleared = false;         // the scene target's colour was cleared since that resolve
    const void* wrote[k_wrote_max] = {}; int nwrote = 0; bool full = false;
    const void* last = nullptr;   // the last texture noted (a pass's draws all name the same target: one compare)
    void begin() { live = nullptr; live_draw = -1; cleared = false; nwrote = 0; full = false; last = nullptr; }
    /// A draw's first target, a cleared texture, a resolve's or a copy's destination.
    void write(const void* t) {
        if (t == nullptr || t == last) return;
        last = t;
        for (int i = 0; i < nwrote; ++i) if (wrote[i] == t) return;
        if (nwrote < k_wrote_max) wrote[nwrote++] = t; else full = true;
    }
    bool written(const void* t) const { for (int i = 0; i < nwrote; ++i) if (wrote[i] == t) return true; return false; }
    /// A resolve into dst. scene: its source is this frame's scene target after its pass. draw: the frame's draw count now.
    void resolve(const void* dst, bool scene, int draw) { write(dst); if (scene && dst != nullptr) { live = dst; live_draw = draw; cleared = false; } }
    /// A colour clear of tex. scene: tex is this frame's scene target.
    void clear(const void* tex, bool scene) { write(tex); if (scene && live != nullptr) cleared = true; }
};

/// A draw's output side, from what the hooks track (no context call).
struct Pass {
    bool on = false;              // the Present's gate
    bool overlay = false;         // the overlay phase (between the Present and the game's first clear)
    unsigned rt_n = 0; bool depth = false;   // the targets bound, a depth view bound
    const void* rt0 = nullptr; uint32_t rt_w = 0, rt_h = 0;   // the first target's texture and size
    const void* scene = nullptr; uint32_t scene_draws = 0;    // this frame's scene target so far, and its draws with depth
    int draw = 0;                 // this draw's index in the frame (the frame's draw count before it)
};
/// The gate, the output and the order: this draw replaces the scene the game has just resolved. Cheap; the input is asked from the
/// context only for these.
inline bool candidate(const Pass& p, const Track& t) {
    return p.on && !p.overlay && p.rt_n == 1 && !p.depth && p.rt0 != nullptr && p.rt0 == p.scene && p.scene_draws >= k_scene_draws
        && t.live != nullptr && t.cleared && t.live_draw == p.draw;
}
/// Pixel shader slot 0's texture. rendered: it can be a render target, or it has an eye-2 twin (a rendered image was copied into it).
struct Input { const void* tex = nullptr; uint32_t w = 0, h = 0, samples = 0; bool rendered = false; };
/// judge's answers: the still's draw, or why not.
enum : int { M_FREEZE = 0, M_PASS, M_NONE, M_SHAPE, M_PLAIN, M_LIVE, M_WRITTEN, M_FULL, M_N };
constexpr const char* k_miss_name[M_N] = { "the still", "not such a pass", "no texture", "not the target's size, or multisampled", "not a rendered image",
    "this frame's own resolve", "written this frame", "the frame's list of written textures was full" };
inline int judge(const Pass& p, const Track& t, const Input& in) {
    if (!candidate(p, t)) return M_PASS;
    if (in.tex == nullptr) return M_NONE;
    if (in.samples != 1 || in.w != p.rt_w || in.h != p.rt_h || in.w == 0 || in.h == 0) return M_SHAPE;
    if (!in.rendered) return M_PLAIN;
    if (in.tex == t.live) return M_LIVE;
    if (t.written(in.tex) || in.tex == p.rt0) return M_WRITTEN;
    if (t.full) return M_FULL;   // (the list could not hold every texture written this frame: not known to be stale)
    return M_FREEZE;
}

/// The copy of the live scene into the still (subresource 0 of each): the two textures as their descriptions give them.
/// gpu_write: the default usage (a dynamic, immutable or staging texture is not a destination the GPU may write).
struct Tex { uint32_t w = 0, h = 0, samples = 0, fmt = 0; bool gpu_write = false; };
enum : int { C_OK = 0, C_SIZE, C_MSAA, C_FORMAT, C_USAGE, C_N };
constexpr const char* k_copy_name[C_N] = { "copied", "another size", "multisampled", "another format", "the still is not a texture the GPU may write" };
inline int copy_ok(const Tex& still, const Tex& live) {
    if (still.w != live.w || still.h != live.h || still.w == 0 || still.h == 0) return C_SIZE;
    if (still.samples != 1 || live.samples != 1) return C_MSAA;
    if (still.fmt != live.fmt) return C_FORMAT;   // (the same format, not only the same family: nothing to argue about)
    if (!still.gpu_write) return C_USAGE;
    return C_OK;
}

/// One Bushido window for its log line (render thread): Presents with the gate on and frames with the still replaced, by state
/// group (bucket); the copies; frames whose eye 2 got eye 1's image (no twin of the live scene, or none for the still); passes
/// that matched the output and the order by what their input was; copies refused.
struct Stats {
    uint32_t on[4] = {}, rep[4] = {}, copies = 0, mono = 0, cand = 0, miss[M_N] = {}, refused[C_N] = {};
    uint32_t last_frame = 0xFFFFFFFFu;
    void gate_on(int word) { on[bucket(word)]++; }
    void replaced(uint32_t frame, int word, bool eye2) {
        copies++; if (!eye2) mono++;
        if (frame != last_frame) { last_frame = frame; rep[bucket(word)]++; }
    }
};
inline int app(char* s, size_t n, int k, const char* fmt, ...) {
    if (s == nullptr || k < 0 || static_cast<size_t>(k) >= n) return k;
    va_list ap; va_start(ap, fmt); const int j = vsnprintf(s + k, n - static_cast<size_t>(k), fmt, ap); va_end(ap);
    return j < 0 ? k : k + j;
}
/// The window line's part (after "the game's still: "). Returns the length written.
inline int line(char* s, size_t n, const Stats& x, bool setting) {
    if (s == nullptr || n == 0) return 0;
    s[0] = 0;
    const uint32_t on = x.on[0] + x.on[1] + x.on[2] + x.on[3], rep = x.rep[0] + x.rep[1] + x.rep[2] + x.rep[3];
    if (!setting) return app(s, n, 0, "left as the game draws it (od_bushido_live 0)");
    if (on == 0) return app(s, n, 0, "not looked for (no Present of this window had a battle in the headset's 3D view with the gestures and Auron's on)");
    int k = app(s, n, 0, "replaced by the live scene in %u of %u frames (states 1-2 %u/%u, 3 %u/%u, 4 %u/%u, 5-10 %u/%u)", rep, on,
                x.rep[0], x.on[0], x.rep[1], x.on[1], x.rep[2], x.on[2], x.rep[3], x.on[3]);
    if (x.mono) k = app(s, n, k, ", eye 2 from eye 1's image in %u", x.mono);
    uint32_t ref = 0; for (int i = 1; i < C_N; ++i) ref += x.refused[i];
    k = app(s, n, k, "; matched but not copied %u", ref);
    if (ref) { const char* sep = " ("; for (int i = 1; i < C_N; ++i) if (x.refused[i]) { k = app(s, n, k, "%s%s %u", sep, k_copy_name[i], x.refused[i]); sep = ", "; } k = app(s, n, k, ")"); }
    uint32_t other = 0; for (int i = M_NONE; i < M_N; ++i) other += x.miss[i];
    if (other) {
        k = app(s, n, k, "; other full-screen draws over the cleared scene right after its resolve %u", other);
        const char* sep = " ("; for (int i = M_NONE; i < M_N; ++i) if (x.miss[i]) { k = app(s, n, k, "%sinput %s %u", sep, k_miss_name[i], x.miss[i]); sep = ", "; } k = app(s, n, k, ")");
    }
    if (rep == 0 && ref == 0) k = app(s, n, k, " -> the still's draw was NOT recognised in this window (or the game showed none)");
    return k;
}

}  // namespace odst
