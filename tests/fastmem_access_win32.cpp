// SPDX-License-Identifier: GPL-3.0-or-later
#include "core/types.h"

// Keep the faulting access in a separate translation unit so the compiler
// emits the caller's SEH scope even when asynchronous exceptions are off.
void fastmem_test_access(volatile ds::u8* address, bool store) {
  const ds::u8 value = *address;
  if (store) *address = value;
}
