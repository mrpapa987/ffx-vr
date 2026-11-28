// ffxvr_resfix.h: res-fix (28 Nov 2026; ABI 77): the game's Esc-menu resolution label and the video page's apply, made safe for a
// Resolution the display does not list (crash-1440's root cause, design-notes "The 1440p crash: the Esc menu's resolution
// label"). Pure: no Windows, no CRT (it is also built freestanding, 32-bit, by resfix_chk, which runs the patched machine code).
// ffxvr_native.cpp has the two stubs and the patch (ffxvr_res_patch); the addresses are the owner's FFX.exe's (image base
// 0x400000, loaded elsewhere: every absolute operand below is rebased, the rest is not).
//
// The label (0x6FCCA0, the video page's setup, from 0x6FF020 at the title scene's init): sprintf([ebp-0x1C], "%dx%d",
// modes[i].w, modes[i].h) through MSVCR110's sprintf (IAT slot 0xB0C3DC, the call at 0x6FCCFD), into 12 bytes under the
// function's /GS cookie at [ebp-0x10]. i is the menu's +0xD8: -1 from the ctor (0x68DFD0), set by the list builder (0x6FEDF0)
// only to the mode that equals g_Settings' Resolution (its +4 word, the halves sign-extended), and by the apply (0x6FF30E) to
// the mode it has just written into Resolution. With a Resolution the display does not list, i stays -1 and modes[-1] is the
// 28 bytes before the heap array: a label of 12 characters or more overruns the cookie, and the check kills the game with
// 0xC0000409 at the title (no exception, no dump). The stub writes the same text into at most 12 bytes, with g_Settings' size
// in the -1 case.
//
// The apply (0x6FF290, FFEscMenu_applyVideoSettings): the page's 12 values come back from the menu's UI script (0x6FED60 reads
// them through the UI library's imports), so what the resolution spinner hands back after starting from a label that is not
// in its list cannot be read from the exe. Whenever the choice differs from +0xD8 the apply reads modes[choice] with no bound
// (0x6FF2D7) and writes it into Resolution. The second stub makes a choice outside 0..count-1 (or with no list) equal to +0xD8,
// so the game's own compare skips the change; with +0xD8 at -1 (Resolution unlisted) it does so for every choice (chain review R-1).
#pragma once
#include <cstddef>
#include <cstdint>

namespace res {

constexpr uint32_t k_image = 0x400000;          // the exe's preferred base (the addresses below)
constexpr uint32_t k_label_call = 0x6FCCFD;     // call dword ptr [0xB0C3DC]: FF 15 + the slot (rebased)
constexpr uint32_t k_label_ctx = 0x6FCCF7;      // the 18 bytes checked: push "%dx%d"; push eax; call [slot]; mov eax,[esi+0xD4]
constexpr uint32_t k_sprintf_slot = 0xB0C3DC;   // MSVCR110 sprintf's IAT slot
constexpr uint32_t k_fmt = 0xB4C6E8;            // "%dx%d"
constexpr uint32_t k_choice_site = 0x6FF2C3;    // in the apply: mov edi,[esi]; mov eax,[ebx+0xD8]; cmp edi,eax; setne cl; mov [ebp-0x16],cl; cmp edi,eax
constexpr uint32_t k_settings_ptr = 0x022FB504; // g_Settings' pointer (Resolution at +4: W << 16 | H)
constexpr int k_label_n = 12;                   // [ebp-0x1C] up to the cookie at [ebp-0x10]
constexpr uint32_t k_menu_count = 0xD4, k_menu_index = 0xD8, k_menu_modes = 0xDC;   // the menu's list: count, index, modes (28 bytes each: w, h, ...)
constexpr int k_label_ctx_n = 18, k_label_patch_n = 6, k_choice_n = 18, k_choice_ctx_n = 26;

inline uint32_t rd32(const uint8_t* p) { return uint32_t(p[0]) | uint32_t(p[1]) << 8 | uint32_t(p[2]) << 16 | uint32_t(p[3]) << 24; }
inline void wr32(uint8_t* p, uint32_t v) { p[0] = uint8_t(v); p[1] = uint8_t(v >> 8); p[2] = uint8_t(v >> 16); p[3] = uint8_t(v >> 24); }

/// "%dx%d" of (w, h) into buf, n bytes with its NUL (n >= 1), cut as snprintf cuts it; returns the characters written.
inline int fmt_wh(char* buf, int n, int w, int h) {
    if (buf == nullptr || n <= 0) return 0;
    char t[32]; int k = 0;
    for (int part = 0; part < 2; ++part) {
        const int v = part == 0 ? w : h;
        if (part == 1) t[k++] = 'x';
        uint32_t u = v < 0 ? 0u - static_cast<uint32_t>(v) : static_cast<uint32_t>(v);
        if (v < 0) t[k++] = '-';
        char d[10]; int nd = 0;
        do { d[nd++] = static_cast<char>('0' + u % 10u); u /= 10u; } while (u != 0u);
        while (nd > 0) t[k++] = d[--nd];
    }
    const int m = k < n - 1 ? k : n - 1;
    for (int i = 0; i < m; ++i) buf[i] = t[i];
    buf[m] = 0;
    return m;
}
/// g_Settings' Resolution word as 0x6FEDF0 compares it with a mode: the high half and the low half, each sign-extended.
inline void settings_wh(uint32_t word, int* w, int* h) { *w = static_cast<int16_t>(word >> 16); *h = static_cast<int16_t>(word & 0xFFFFu); }
/// The label (res_label_stub): (w, h) as the game read them from modes[+0xD8]; (sw, sh) g_Settings' Resolution (have: it
/// could be read). A valid index only ever names the mode equal to Resolution, so (w, h) == (sw, sh) is the game's own label,
/// written as it would be; anything else is the -1 case (what lies before the list), and the label is Resolution's size.
/// Unreadable settings: (w, h), bounded. At most k_label_n bytes. Returns true when the text is not the game's (w, h); *len
/// the characters written.
inline bool label(char* buf, int w, int h, bool have, int sw, int sh, int* len) {
    const bool fix = have && (w != sw || h != sh);
    const int n = fix ? fmt_wh(buf, k_label_n, sw, sh) : fmt_wh(buf, k_label_n, w, h);
    if (len != nullptr) *len = n;
    return fix;
}
/// The apply's resolution choice (res_choice_stub): the page's choice ch against the menu's index cur and its list (count
/// entries; modes: the list is there). cur < 0 (a Resolution the display does not list): cur for every choice, so the apply never
/// changes Resolution (chain review R-1: the page's spinner started from a label that is none of its entries, so whatever it hands
/// back is not known to be the player's pick). A listed cur: the same as cur is no change (the game skips it); another mode of the
/// list is the player's choice; anything else (negative, past the end, no list) is cur, so nothing is read or written.
inline int choice(int ch, int cur, uint32_t count, bool modes) {
    if (cur < 0) return cur;
    if (ch == cur) return ch;
    if (modes && ch >= 0 && static_cast<uint32_t>(ch) < count) return ch;
    return cur;
}

/// The label call's bytes at k_label_ctx (b: 18 bytes) for an image loaded at base: push imm32 (the "%dx%d", rebased), push
/// eax, call dword ptr [the slot, rebased], mov eax,[esi+0xD4].
inline bool label_site_ok(const uint8_t* b, uint32_t base) {
    static const uint8_t tail[6] = { 0x8B, 0x86, 0xD4, 0x00, 0x00, 0x00 };
    if (b[0] != 0x68 || rd32(b + 1) != base + (k_fmt - k_image) || b[5] != 0x50 || b[6] != 0xFF || b[7] != 0x15) return false;
    if (rd32(b + 8) != base + (k_sprintf_slot - k_image)) return false;
    for (int i = 0; i < 6; ++i) if (b[12 + i] != tail[i]) return false;
    return true;
}
/// The label patch over the call's 6 bytes at site (its run-time address): call rel32 to stub, nop.
inline void label_patch(uint8_t* out, uint32_t site, uint32_t stub) { out[0] = 0xE8; wr32(out + 1, stub - (site + 5u)); out[5] = 0x90; }
/// The apply's bytes at k_choice_site and the two instructions after (b: 26 bytes; nothing in them is rebased).
constexpr uint8_t k_choice_orig[k_choice_ctx_n] = { 0x8B, 0x3E, 0x8B, 0x83, 0xD8, 0x00, 0x00, 0x00, 0x3B, 0xF8, 0x0F, 0x95, 0xC1,
                                                    0x88, 0x4D, 0xEA, 0x3B, 0xF8,   0x74, 0x3D, 0x8B, 0x83, 0xDC, 0x00, 0x00, 0x00 };
inline bool choice_site_ok(const uint8_t* b) { for (int i = 0; i < k_choice_ctx_n; ++i) if (b[i] != k_choice_orig[i]) return false; return true; }
/// The apply patch over its 18 bytes at site: push esi (the page's values); push ebx (the menu); call rel32 to the stdcall stub
/// (which returns +0xD8 in eax, s[0] made safe); then the game's own mov edi,[esi]; cmp edi,eax; setne cl; mov [ebp-0x16],cl,
/// and a nop: its je at +18 reads the flags of that cmp, as before (setne and mov leave them).
inline void choice_patch(uint8_t* out, uint32_t site, uint32_t stub) {
    static const uint8_t after[11] = { 0x8B, 0x3E, 0x3B, 0xF8, 0x0F, 0x95, 0xC1, 0x88, 0x4D, 0xEA, 0x90 };
    out[0] = 0x56; out[1] = 0x53; out[2] = 0xE8; wr32(out + 3, stub - (site + 7u));
    for (int i = 0; i < 11; ++i) out[7 + i] = after[i];
}

}  // namespace res
