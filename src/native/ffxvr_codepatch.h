// SPDX-License-Identifier: MIT
// ffxvr_codepatch.h: the cull patches' live write (fh-patches, Dec 2026). Pure: no Windows, no CRT beyond memcpy; tested by
// tests/codepatch/codepatch_test.cpp (run by tests/odsword/run.sh). ffxvr_native.cpp has the patch table (g_patches), the stub
// and the write itself (patch_apply, code_write_q).
//
// The five cull patches ("Never hide distant characters", "Draw the whole scene"; docs/native-patches.md rows 12-15) are
// switched on and off while the game runs: from F8 on the render thread, while the main thread (and possibly other threads)
// may be inside the very instructions being changed. A plain memcpy can be seen half-written, and even a whole write is only
// safe if every thread that is stopped at an instruction boundary inside the changed bytes finds an instruction boundary
// there afterwards too. So each write here obeys two rules (the first checked at run time before anything is written; the
// second follows from the exact bytes, which are checked at run time, and is proved for each patch by the unit test):
//   1. Atomic: the changed bytes lie inside one aligned 8-byte block, which is replaced by one lock cmpxchg8b
//      (InterlockedCompareExchange64), the other bytes of the block written back as they were. Image bases are 64 KB
//      aligned, so a site's place in its block is the same in the file and at run time (checked at run time anyway).
//   2. Boundaries kept: the first changed byte starts an instruction both before and after, and no instruction starts
//      strictly inside the changed bytes, before or after. A thread stopped anywhere then resumes on a whole instruction of
//      either version, never in the middle of one (boundary_safe below). That holds both ways, so turning a patch off is
//      exactly as safe as turning it on.
// That is the guarantee Windows' own hot-patching relies on (an atomic write of whole instructions), followed by
// FlushInstructionCache. Intel's strict cross-modifying-code protocol also asks the executing threads to serialise, which
// nothing can make them do short of suspending them; in practice an aligned locked write is fetched whole or not at all,
// which is what hot-patching tools (and this file's older siblings: the stick reprojection's and the limiter probe's call
// sites) rely on.
//
// What that changed in the patches themselves (behaviour identical):
// - 0x82E378 `74 B2` (je) became `66 90` (one 2-byte nop) instead of `90 90` (two nops): with two, a thread stopped between
//   them would, after a restore, resume on the je's second byte (B2 = mov dl, imm8).
// - 0x663CC0 and 0x663A30 (thiscall, ret 4) began `B0 01 C2 04 00` (mov al,1; ret 4) over `55 8B EC 81 EC`
//   (push ebp; mov ebp,esp; sub esp,imm32): a thread stopped after the push or the mov would resume inside the new bytes,
//   and one stopped between mov al,1 and ret 4 would, after a restore, resume on EC (in al,dx). Now the first three bytes
//   stay, and the 6-byte sub at +3 is replaced by a 5-byte `jmp` to a stub that undoes the push and returns visible:
//   `pop ebp; mov al,1; ret 4` (k_ret1_stub). The stub lives for the rest of the process (a thread may be inside it).
#pragma once
#include <cstdint>
#include <cstring>

namespace cpatch {

constexpr int k_entry_at = 3;                                                   // the entry patches write at +3 (the sub esp, imm32)
constexpr uint8_t k_entry_head[5] = { 0x55, 0x8B, 0xEC, 0x81, 0xEC };          // push ebp; mov ebp,esp; sub esp, imm32 (its first 2 bytes)
constexpr uint8_t k_ret1_stub[6] = { 0x5D, 0xB0, 0x01, 0xC2, 0x04, 0x00 };     // pop ebp; mov al,1; ret 4

/// Where the n bytes at addr lie in their aligned 8-byte block: *q the block's address, *off the first byte's place in it.
/// False (nothing set) when n is not 1..8 or the bytes do not fit in one block.
inline bool qword_span(uint32_t addr, int n, uint32_t* q, int* off) {
    if (n < 1 || n > 8) return false;
    const int o = static_cast<int>(addr & 7u);
    if (o + n > 8) return false;
    if (q != nullptr) *q = addr & ~7u;
    if (off != nullptr) *off = o;
    return true;
}
/// The block's value with the n bytes at off replaced by b; the other 8 - n bytes as in cur (memory order, as the CPU sees
/// the block). off + n must be <= 8 (qword_span).
inline uint64_t qword_with(uint64_t cur, int off, const uint8_t* b, int n) {
    uint8_t x[8]; memcpy(x, &cur, 8);
    memcpy(x + off, b, static_cast<size_t>(n));
    uint64_t v; memcpy(&v, x, 8);
    return v;
}
/// True when the n bytes at off in the block value cur are exactly b.
inline bool qword_has(uint64_t cur, int off, const uint8_t* b, int n) {
    uint8_t x[8]; memcpy(x, &cur, 8);
    return memcmp(x + off, b, static_cast<size_t>(n)) == 0;
}
/// The rel32 of a 5-byte jmp / call whose first byte is at `at`, to `to`.
inline uint32_t rel32(uint32_t at, uint32_t to) { return to - (at + 5u); }
/// The 5 bytes `jmp to` for an instruction at `at`.
inline void jmp5(uint8_t* out, uint32_t at, uint32_t to) {
    const uint32_t r = rel32(at, to);
    out[0] = 0xE9; out[1] = uint8_t(r); out[2] = uint8_t(r >> 8); out[3] = uint8_t(r >> 16); out[4] = uint8_t(r >> 24);
}
/// Rule 2 above. old_starts / new_starts: bit i set = an instruction starts at byte i of the block, before / after the write;
/// [off, off + n) the bytes written.
inline bool boundary_safe(uint8_t old_starts, uint8_t new_starts, int off, int n) {
    if (off < 0 || n < 1 || off + n > 8) return false;
    if (((old_starts >> off) & 1u) == 0 || ((new_starts >> off) & 1u) == 0) return false;
    unsigned inner = 0;
    for (int i = off + 1; i < off + n; ++i) inner |= 1u << i;
    return (old_starts & inner) == 0 && (new_starts & inner) == 0;
}

}  // namespace cpatch
