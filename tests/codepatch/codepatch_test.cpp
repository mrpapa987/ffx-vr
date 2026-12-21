// SPDX-License-Identifier: MIT
// codepatch_test.cpp -- the cull patches' live write (fh-patches, Dec 2026): the pure helpers of ffxvr_codepatch.h, and the real
// patch code of ffxvr_native.cpp (cut out by cut_patch.py into ffxvr_codepatch_glue.inc) run behind Windows stand-ins on a fake
// FFX.exe image. g++ on Linux (64-bit: the 32-bit rel32 maths are the same modulo 2^32). Run: tests/odsword/run.sh
//
// The safety argument (ffxvr_codepatch.h) is checked on the bytes themselves: a small length decoder (only the opcodes these
// sites hold) finds the instruction starts in the patched 8-byte block before and after each write, and boundary_safe must hold
// both ways. The old bytes (90 90 at 0x82E378, B0 01 C2 04 00 over the entries) are shown to fail the same check.
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>

#include "ffxvr_codepatch.h"

static int g_fail = 0, g_n = 0;
static void check(bool ok, const char* what) { g_n++; if (!ok) g_fail++; printf("%s  %s\n", ok ? "PASS" : "FAIL", what); }

// -- a length decoder for the opcodes at these sites only -----------------------------------------------------------------------
// Returns the instruction's length, 0 for an unconditional transfer's end (ret / jmp: nothing falls through), -1 unknown.
static int ilen(const uint8_t* p, bool* stop) {
    *stop = false;
    switch (p[0]) {
    case 0x55: case 0x5D: case 0x90: return 1;                     // push ebp, pop ebp, nop
    case 0x8B: return p[1] == 0xEC ? 2 : -1;                       // mov ebp, esp
    case 0x81: return p[1] == 0xEC ? 6 : -1;                       // sub esp, imm32
    case 0x74: case 0x75: return 2;                                // je / jne rel8
    case 0xEB: *stop = true; return 2;                             // jmp rel8
    case 0xE9: *stop = true; return 5;                             // jmp rel32
    case 0x66: return p[1] == 0x90 ? 2 : -1;                       // the 2-byte nop
    case 0xB0: return 2;                                           // mov al, imm8
    case 0xC2: *stop = true; return 3;                             // ret imm16
    default: return -1;
    }
}
/// Instruction starts in the 8-byte block at blk, decoding from byte `from` (an instruction start) until past `until` or a
/// transfer; bit i = a start at byte i. -1 (all bits) when an opcode is unknown, so the check fails loudly.
static unsigned starts(const uint8_t* blk, int from, int until) {
    unsigned m = 0;
    for (int i = from; i < until && i < 8;) {
        bool stop = false; const int n = ilen(blk + i, &stop);
        if (n < 0) return 0xFFu;
        m |= 1u << i;
        if (stop) break;
        i += n;
    }
    return m;
}

// -- 1. the helpers ---------------------------------------------------------------------------------------------------------------
static void test_helpers() {
    uint32_t q = 0; int off = -1;
    check(cpatch::qword_span(0x663CC3, 5, &q, &off) && q == 0x663CC0 && off == 3, "qword_span: 0x663CC0's write at +3, 5 bytes, fills its block's bytes 3-7");
    check(cpatch::qword_span(0x663A33, 5, &q, &off) && q == 0x663A30 && off == 3, "qword_span: 0x663A30's the same");
    check(cpatch::qword_span(0x82E32A, 2, &q, &off) && q == 0x82E328 && off == 2, "qword_span: 0x82E32A, bytes 2-3 of its block");
    check(cpatch::qword_span(0x82E378, 2, &q, &off) && q == 0x82E378 && off == 0, "qword_span: 0x82E378, bytes 0-1");
    check(cpatch::qword_span(0x6603D1, 2, &q, &off) && q == 0x6603D0 && off == 1, "qword_span: 0x6603D1, bytes 1-2");
    q = 7; off = 9;
    check(!cpatch::qword_span(0x663CC4, 5, &q, &off) && q == 7 && off == 9, "qword_span: 5 bytes from block byte 4 straddle two blocks: refused, nothing set");
    check(!cpatch::qword_span(0x1007, 2, nullptr, nullptr) && cpatch::qword_span(0x1007, 1, nullptr, nullptr), "qword_span: the last byte of a block alone fits, two from it do not");
    check(!cpatch::qword_span(0x1000, 0, nullptr, nullptr) && !cpatch::qword_span(0x1000, 9, nullptr, nullptr) && cpatch::qword_span(0x1000, 8, nullptr, nullptr), "qword_span: 1..8 bytes only");

    const uint8_t blk[8] = { 0x11, 0x22, 0x33, 0x44, 0x55, 0x66, 0x77, 0x88 };
    uint64_t cur; memcpy(&cur, blk, 8);
    const uint8_t w[3] = { 0xA1, 0xA2, 0xA3 };
    const uint64_t nv = cpatch::qword_with(cur, 4, w, 3);
    uint8_t got[8]; memcpy(got, &nv, 8);
    const uint8_t want[8] = { 0x11, 0x22, 0x33, 0x44, 0xA1, 0xA2, 0xA3, 0x88 };
    check(memcmp(got, want, 8) == 0, "qword_with: the written bytes in place, the other five as they were");
    check(cpatch::qword_has(nv, 4, w, 3) && !cpatch::qword_has(cur, 4, w, 3) && cpatch::qword_has(cur, 0, blk, 8), "qword_has");

    uint8_t j[5]; cpatch::jmp5(j, 0x1000, 0x2000);
    check(j[0] == 0xE9 && j[1] == 0xFB && j[2] == 0x0F && j[3] == 0 && j[4] == 0 && cpatch::rel32(0x2000, 0x1000) == 0xFFFFEFFBu, "jmp5 / rel32: to - (at + 5), both directions");

    check(cpatch::boundary_safe(0x0B, 0x0B, 3, 5) && !cpatch::boundary_safe(0x1B, 0x0B, 3, 5) && !cpatch::boundary_safe(0x0B, 0x4B, 3, 5),
          "boundary_safe: a start inside the written bytes, before or after, fails");
    check(!cpatch::boundary_safe(0x03, 0x0B, 3, 5) && !cpatch::boundary_safe(0x0B, 0x03, 3, 5), "boundary_safe: the first written byte must start an instruction before and after");
    check(!cpatch::boundary_safe(0xFF, 0xFF, 4, 5) && !cpatch::boundary_safe(0x01, 0x01, -1, 2), "boundary_safe: out of the block: false");
}

// -- 2. the bytes: the new patches keep every boundary both ways, the old ones did not ---------------------------------------------
static bool both_ways(const uint8_t* a, const uint8_t* b, int from, int off, int n) {
    const unsigned sa = starts(a, from, off + n), sb = starts(b, from, off + n);
    return cpatch::boundary_safe(static_cast<uint8_t>(sa), static_cast<uint8_t>(sb), off, n) && cpatch::boundary_safe(static_cast<uint8_t>(sb), static_cast<uint8_t>(sa), off, n);
}
static void test_layouts() {
    // the entries: push ebp; mov ebp, esp; sub esp, 0x80 (the imm32 is the game's; the check does not depend on it)
    const uint8_t entry[8] = { 0x55, 0x8B, 0xEC, 0x81, 0xEC, 0x80, 0x00, 0x00 };
    uint8_t now[8]; memcpy(now, entry, 8); cpatch::jmp5(now + 3, 0x663CC3, 0x10000000);
    check(memcmp(entry, cpatch::k_entry_head, 5) == 0 && starts(entry, 0, 8) == 0x0B, "the entry 55 8B EC 81 EC: instructions start at 0, 1, 3");
    check(starts(now, 0, 8) == 0x0B, "the patched entry 55 8B EC E9 rel32: still 0, 1, 3 (the jmp ends the block)");
    check(both_ways(entry, now, 0, cpatch::k_entry_at, 5), "the entry patch (jmp at +3 over the sub): boundary-safe on and off");
    uint8_t old[8]; memcpy(old, entry, 8); const uint8_t oldp[5] = { 0xB0, 0x01, 0xC2, 0x04, 0x00 }; memcpy(old, oldp, 5);
    check(starts(old, 0, 8) == 0x05 && !both_ways(entry, old, 0, 0, 5), "the OLD entry patch B0 01 C2 04 00 over the prologue: starts 0, 2 against 0, 1, 3: not safe (why it changed)");
    // the stub returns as the old patch did, and undoes the push the kept prologue made
    bool stop = false; int i = 0, n = 0, pops = 0; bool ret4 = false;
    while (i < 6 && (n = ilen(cpatch::k_ret1_stub + i, &stop)) > 0) { if (cpatch::k_ret1_stub[i] == 0x5D) pops++; if (stop) { ret4 = cpatch::k_ret1_stub[i] == 0xC2 && cpatch::k_ret1_stub[i + 1] == 4 && cpatch::k_ret1_stub[i + 2] == 0; break; } i += n; }
    check(pops == 1 && cpatch::k_ret1_stub[0] == 0x5D && cpatch::k_ret1_stub[1] == 0xB0 && cpatch::k_ret1_stub[2] == 0x01 && ret4 && i + 3 == 6,
          "the stub: pop ebp (the entry's push), mov al, 1, ret 4 (thiscall, one stack argument), nothing else");

    const uint8_t je[2] = { 0x74, 0xB2 }, nop2[2] = { 0x66, 0x90 }, nops[2] = { 0x90, 0x90 };
    check(both_ways(je, nop2, 0, 0, 2), "0x82E378: je -> 66 90 (one 2-byte nop): boundary-safe on and off");
    check(!both_ways(je, nops, 0, 0, 2), "0x82E378: the OLD 90 90 (two nops): a start at +1 inside the je: not safe (why it changed)");
    const uint8_t jne_a[2] = { 0x75, 0x1C }, jmp_a[2] = { 0xEB, 0x1C }, jne_b[2] = { 0x75, 0x1B }, jmp_b[2] = { 0xEB, 0x1B };
    check(both_ways(jne_a, jmp_a, 0, 0, 2) && both_ways(jne_b, jmp_b, 0, 0, 2), "0x82E32A and 0x6603D1: jne -> jmp (same length): boundary-safe on and off");
}

// -- 3. the real code behind stand-ins -----------------------------------------------------------------------------------------
typedef unsigned long DWORD; typedef long long LONG64; typedef int BOOL; typedef void* HANDLE; typedef void* HMODULE;
constexpr DWORD PAGE_READWRITE = 0x04, PAGE_EXECUTE_READ = 0x20, PAGE_EXECUTE_READWRITE = 0x40, MEM_COMMIT = 0x1000, MEM_RESERVE = 0x2000, MEM_RELEASE = 0x8000;
#define __declspec(x)
static uint8_t* g_img = nullptr;                       // the fake FFX.exe, loaded at a 64 KB boundary as a real image is
static int g_vp_fail = 0, g_cas_fail = 0, g_cas_n = 0, g_flush_n = 0, g_alloc_n = 0, g_diags = 0;
static uintptr_t g_cas_last = 0, g_flush_last = 0; static size_t g_flush_len = 0;
static char g_last_diag[512];
static void diag(const char* f, ...) { va_list ap; va_start(ap, f); vsnprintf(g_last_diag, sizeof(g_last_diag), f, ap); va_end(ap); g_diags++; printf("      %s\n", g_last_diag); }
static HMODULE GetModuleHandleA(const char*) { return g_img; }   // gva_to_rt: the image base + (gva - 0x400000)
static HANDLE GetCurrentProcess() { return reinterpret_cast<HANDLE>(-1); }
static BOOL VirtualProtect(void*, size_t, DWORD, DWORD* old) { if (g_vp_fail) { g_vp_fail--; return 0; } *old = PAGE_EXECUTE_READ; return 1; }
static void* VirtualAlloc(void*, size_t n, DWORD, DWORD) { g_alloc_n++; return aligned_alloc(16, n < 16 ? 16 : n); }
static BOOL VirtualFree(void* p, size_t, DWORD) { free(p); return 1; }
static BOOL FlushInstructionCache(HANDLE, const void* p, size_t n) { g_flush_n++; g_flush_last = reinterpret_cast<uintptr_t>(p); g_flush_len = n; return 1; }
static LONG64 InterlockedCompareExchange64(volatile LONG64* d, LONG64 x, LONG64 c) {
    g_cas_n++; g_cas_last = reinterpret_cast<uintptr_t>(d);
    if (g_cas_fail) { g_cas_fail--; return c ^ 1; }   // another writer got there first: nothing written
    return __sync_val_compare_and_swap(d, c, x);
}
#include "ffxvr_codepatch_glue.inc"

static uint8_t* rt(uintptr_t gva) { return g_img + (gva - 0x400000); }
static uint8_t* blk(uintptr_t gva) { return rt(gva & ~static_cast<uintptr_t>(7)); }
static const uintptr_t k_sites[5] = { 0x82E32A, 0x82E378, 0x6603D1, 0x663CC0, 0x663A30 };
static void plant() {
    for (uintptr_t s : k_sites) for (int i = -16; i < 24; ++i) rt(s)[i] = static_cast<uint8_t>(0xA0 + ((s + i) & 0x1F));   // neighbours to keep
    const uint8_t a[2] = { 0x75, 0x1C }, b[2] = { 0x74, 0xB2 }, c[2] = { 0x75, 0x1B };
    const uint8_t e1[9] = { 0x55, 0x8B, 0xEC, 0x81, 0xEC, 0x88, 0x00, 0x00, 0x00 }, e2[9] = { 0x55, 0x8B, 0xEC, 0x81, 0xEC, 0x80, 0x00, 0x00, 0x00 };
    memcpy(rt(0x82E32A), a, 2); memcpy(rt(0x82E378), b, 2); memcpy(rt(0x6603D1), c, 2); memcpy(rt(0x663CC0), e1, 9); memcpy(rt(0x663A30), e2, 9);
}
static uint8_t g_snap[5][40];
static void snap() { for (int k = 0; k < 5; ++k) memcpy(g_snap[k], rt(k_sites[k]) - 16, 40); }
static bool same_as_snap(int k) { return memcmp(g_snap[k], rt(k_sites[k]) - 16, 40) == 0; }
static bool all_as_snap() { for (int k = 0; k < 5; ++k) if (!same_as_snap(k)) return false; return true; }
/// Only the written bytes differ from the snapshot (the rest of the 40 around the site as it was).
static bool only_changed(int k, int at, int n) {
    const uint8_t* now = rt(k_sites[k]) - 16;
    for (int i = 0; i < 40; ++i) { const int o = i - 16; if ((o < at || o >= at + n) && now[i] != g_snap[k][i]) return false; }
    return true;
}
static bool safe_now(int k, const uint8_t* before_blk) {   // the block before (copied) and now: boundary-safe both ways
    const uintptr_t s = k_sites[k]; const int off = static_cast<int>(s & 7u);
    const bool entry = k >= 3;
    return both_ways(before_blk, blk(s), entry ? 0 : off, entry ? cpatch::k_entry_at : off, entry ? 5 : 2);
}

static void test_glue() {
    g_img = static_cast<uint8_t*>(aligned_alloc(0x10000, 0x500000));
    memset(g_img, 0xCC, 0x500000);
    plant(); snap();
    uint8_t b[5][8]; for (int k = 0; k < 5; ++k) memcpy(b[k], blk(k_sites[k]), 8);

    // characters: the three branch patches as a set
    int cas0 = g_cas_n, fl0 = g_flush_n;
    int rc = ffxvr_cull_dist_set(1);
    check(rc == 0 && ffxvr_cull_dist_get() == 1 && rt(0x82E32A)[0] == 0xEB && rt(0x82E32A)[1] == 0x1C && rt(0x82E378)[0] == 0x66 && rt(0x82E378)[1] == 0x90
          && rt(0x6603D1)[0] == 0xEB && rt(0x6603D1)[1] == 0x1B, "characters on: EB 1C, 66 90, EB 1B");
    check(only_changed(0, 0, 2) && only_changed(1, 0, 2) && only_changed(2, 0, 2) && same_as_snap(3) && same_as_snap(4), "characters on: nothing else in the image changed (the blocks' other bytes written back as they were)");
    check(g_cas_n - cas0 == 3 && g_flush_n - fl0 == 3 && (g_cas_last & 7u) == 0 && g_flush_last == g_cas_last && g_flush_len == 8, "characters on: one 8-byte exchange per site, on an aligned block, each followed by the cache flush of that block");
    check(safe_now(0, b[0]) && safe_now(1, b[1]) && safe_now(2, b[2]), "characters on: the bytes written keep every instruction boundary (decoded from the image)");
    rc = ffxvr_cull_dist_set(0);
    check(rc == 0 && ffxvr_cull_dist_get() == 0 && all_as_snap(), "characters off: every byte back as it was");

    // the scene: the two entries
    cas0 = g_cas_n;
    rc = ffxvr_cull_scene_set(1);
    const uint32_t stub = static_cast<uint32_t>(reinterpret_cast<uintptr_t>(g_cull_stub));
    uint8_t j1[5], j2[5];
    cpatch::jmp5(j1, static_cast<uint32_t>(reinterpret_cast<uintptr_t>(rt(0x663CC3))), stub);
    cpatch::jmp5(j2, static_cast<uint32_t>(reinterpret_cast<uintptr_t>(rt(0x663A33))), stub);
    check(rc == 0 && ffxvr_cull_scene_get() == 1 && g_cull_stub != nullptr && memcmp(g_cull_stub, cpatch::k_ret1_stub, 6) == 0, "scene on: the stub made (pop ebp; mov al,1; ret 4)");
    check(memcmp(rt(0x663CC0), cpatch::k_entry_head, 3) == 0 && memcmp(rt(0x663CC3), j1, 5) == 0 && memcmp(rt(0x663A30), cpatch::k_entry_head, 3) == 0 && memcmp(rt(0x663A33), j2, 5) == 0,
          "scene on: both entries keep push ebp; mov ebp, esp and jump to the one stub from +3");
    check(only_changed(3, 3, 5) && only_changed(4, 3, 5) && rt(0x663CC8)[0] == 0x00 && same_as_snap(0) && same_as_snap(1) && same_as_snap(2), "scene on: only bytes 3-7 of each entry changed (the imm32's last byte at +8 untouched)");
    check(g_cas_n - cas0 == 2 && g_alloc_n == 1, "scene on: one exchange each, one stub for both");
    check(safe_now(3, b[3]) && safe_now(4, b[4]), "scene on: boundary-safe (decoded from the image)");
    uint8_t on3[8], on4[8]; memcpy(on3, blk(0x663CC0), 8); memcpy(on4, blk(0x663A30), 8);
    rc = ffxvr_cull_scene_set(0);
    check(rc == 0 && ffxvr_cull_scene_get() == 0 && all_as_snap(), "scene off: every byte back as it was (the imm32 put back from what was read)");
    check(safe_now(3, on3) && safe_now(4, on4), "scene off: boundary-safe from the patched entry back to the game's");
    rc = ffxvr_cull_scene_set(1);
    check(rc == 0 && g_alloc_n == 1 && memcmp(rt(0x663CC3), j1, 5) == 0, "scene on again: the same stub (it lives for the process)");

    // refusals: nothing written
    rt(0x663CC4)[0] ^= 0xFF; snap();   // another mod changed our jmp
    rc = ffxvr_cull_scene_set(0);
    check(rc == -3 && ffxvr_cull_scene_get() == 1 && all_as_snap(), "scene off over a jmp someone else changed: -3, nothing written, still reported on");
    rt(0x663CC4)[0] ^= 0xFF;
    check(ffxvr_cull_scene_set(0) == 0 && ffxvr_cull_scene_get() == 0, "scene off once the jmp is ours again");
    plant(); snap();
    rt(0x6603D1)[0] = 0xE9;            // another mod at the third site
    rc = ffxvr_cull_dist_set(1);
    check(rc == -3 && ffxvr_cull_dist_get() == 0 && rt(0x82E32A)[0] == 0x75 && rt(0x82E378)[0] == 0x74, "characters on with the third site not as expected: -3, the first two put back (the set is all or nothing)");
    plant(); snap();
    g_vp_fail = 1;
    rc = ffxvr_cull_dist_set(1);
    check(rc == -4 && ffxvr_cull_dist_get() == 0 && all_as_snap(), "VirtualProtect failing: -4, nothing written");
    g_cas_fail = 1;
    rc = ffxvr_cull_scene_set(1);
    check(rc == -6 && ffxvr_cull_scene_get() == 0 && all_as_snap(), "the block changing under the exchange: -6, nothing written");
    const uint8_t x[5] = { 0x90, 0x90, 0x90, 0x90, 0x90 };
    rc = code_write_q(rt(0x663CC4), rt(0x663CC4), x, 5);
    check(rc == -5 && all_as_snap(), "a write that would straddle two 8-byte blocks: -5, not touched");
    check(patch_apply(5, true) == -1 && patch_apply(-1, true) == -1, "an index out of the table: -1");
    free(g_img);
}

int main() {
    test_helpers();
    test_layouts();
    test_glue();
    printf("%d checks, %d failed\n", g_n, g_fail);
    return g_fail ? 1 : 0;
}
