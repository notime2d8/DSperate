// SPDX-License-Identifier: GPL-3.0-or-later
// DSperate - Nintendo DS emulator. Copyright (C) 2026 DSperate contributors.
//
// AArch64 backend: the host register convention shared by the stubs and the
// translator. Nothing outside a64/ sees this.
#pragma once
#include "core/cpu/jit/jit_internal.h"

namespace ds::jit {

// ---- host register convention --------------------------------------------
// Guest registers are pinned; every block and stub agrees on this map, so
// linked blocks reconcile nothing at the edge.
//
//   x0-x7, x16, x17   scratch (also C call arguments)
//   w8                cycle budget minus one (bit 31 set => leave): one `tbnz`
//                     tests it; the stubs add/subtract the one at the boundary
//   x9-x13            guest r8-r12   (caller-saved: the call stubs spill them)
//   x14               page-table base for this CPU
//   x15               per-page timing table (timing9 or timing7)
//   x18               base of the code arena: the branch LUTs sit at its front
//                     and every block pointer is a 32-bit offset from it, so
//                     one register serves the dispatch probe and the jump.
//                     Linux leaves the platform register alone; C code may
//                     clobber it, so the call stubs reload it like x14/x15.
//   x19-x26           guest r0-r7    (callee-saved: survive C calls)
//   x27, x28          guest r13, r14
//   x29               CpuContext*
//   x30               link register: stubs called with `bl` read their literal
//                     arguments (instruction, key, ...) through it
//
// Guest NZCV live in the host NZCV; the rest of CPSR lives in memory.
constexpr u32 R_BUDGET = 8, R_PT = 14, R_TIM = 15, R_LR = 30;
#if defined(_WIN32)
// x18 remains the TEB. Keep x29 as the Windows frame pointer. Guest LR
// moves from x28 into volatile x16, which the C-call stubs spill.
constexpr u32 R_CTX = 28, R_GUEST_LR = 16, R_FN = 6;
#else
constexpr u32 R_ARENA = 18, R_CTX = 29, R_GUEST_LR = 28, R_FN = 16;
#endif
constexpr u32 SCRATCH0 = 0, SCRATCH1 = 1, SCRATCH2 = 2, SCRATCH3 = 3, SCRATCH4 = 4, SCRATCH5 = 5, SCRATCH6 = 6, SCRATCH7 = 7;

inline constexpr u32 host_reg(u32 guest) {
  return guest < 8 ? 19 + guest : guest < 13 ? 9 + (guest - 8) : guest == 13 ? 27 : R_GUEST_LR;
}
inline constexpr bool host_reg_callee_saved(u32 guest) { return guest < 8 || (guest >= 13 && host_reg(guest) >= 19); }

} // namespace ds::jit
