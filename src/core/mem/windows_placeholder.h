// SPDX-License-Identifier: GPL-3.0-or-later
#pragma once

#include "core/types.h"

#include <cstdio>
#include <cstdlib>
#include <windows.h>

namespace ds::mem::win {

inline u8* reserve(size_t bytes) {
  return static_cast<u8*>(VirtualAlloc2(GetCurrentProcess(), nullptr, bytes,
                                       MEM_RESERVE | MEM_RESERVE_PLACEHOLDER, PAGE_NOACCESS, nullptr, 0));
}

inline HANDLE section(size_t bytes) {
  const u64 size = bytes;
  return CreateFileMappingW(INVALID_HANDLE_VALUE, nullptr, PAGE_READWRITE,
                            static_cast<DWORD>(size >> 32), static_cast<DWORD>(size), nullptr);
}

// Split the placeholder containing addr into an exact replaceable range.
// The prefix, if there is one, must be split first.
inline bool isolate(u8* addr, size_t bytes) {
  MEMORY_BASIC_INFORMATION region{};
  if (!VirtualQuery(addr, &region, sizeof(region)) || region.State != MEM_RESERVE || region.RegionSize < bytes)
    return false;
  auto* start = static_cast<u8*>(region.AllocationBase);
  constexpr DWORD split = MEM_RELEASE | MEM_PRESERVE_PLACEHOLDER;
  if (start != addr && !VirtualFree(start, addr - start, split)) return false;
  return region.RegionSize == bytes || VirtualFree(addr, bytes, split);
}

inline bool map(HANDLE file, u8* addr, size_t bytes, u64 offset, DWORD protect) {
  return MapViewOfFile3(file, GetCurrentProcess(), addr, offset, bytes, MEM_REPLACE_PLACEHOLDER, protect, nullptr, 0) == addr;
}

inline bool unmap(u8* addr) {
  return UnmapViewOfFile2(GetCurrentProcess(), addr, MEM_PRESERVE_PLACEHOLDER) != 0;
}

[[noreturn]] inline void mapping_failed(const char* operation) {
  std::fprintf(stderr, "%s failed (Win32 error %lu)\n", operation, GetLastError());
  std::abort();
}

// All mapped views must first have been returned to placeholders. Release
// the original reservation, including any pieces split on failed grants.
inline void release(u8* base, size_t bytes) {
  if (VirtualFree(base, bytes, MEM_RELEASE | MEM_COALESCE_PLACEHOLDERS)) {
    if (!VirtualFree(base, 0, MEM_RELEASE)) mapping_failed("release coalesced placeholder");
    return;
  }
  // Includes the case where the reservation was never split.
  for (size_t offset = 0; offset < bytes;) {
    MEMORY_BASIC_INFORMATION region{};
    auto* address = base + offset;
    if (!VirtualQuery(address, &region, sizeof(region)) || region.AllocationBase != address ||
        region.State != MEM_RESERVE || !VirtualFree(address, 0, MEM_RELEASE))
      mapping_failed("release placeholder");
    offset += region.RegionSize;
  }
}

} // namespace ds::mem::win
