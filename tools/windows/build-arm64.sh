#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
work=${1:-"$repo/build/windows-arm64-deps"}
mkdir -p "$work"
work=$(cd "$work" && pwd)

llvm_version=20261117
llvm_dir="llvm-mingw-${llvm_version}-ucrt-ubuntu-22.04-x86_64"
sdl3_version=3.4.4
compat_version=2.32.74

fetch() {
  local url=$1 file=$2 hash=$3
  if ! printf '%s  %s\n' "$hash" "$file" | sha256sum --check --status; then
    curl --fail --location --retry 3 "$url" --output "$file.part"
    printf '%s  %s\n' "$hash" "$file.part" | sha256sum --check
    mv "$file.part" "$file"
  fi
}

if [[ -z ${LLVM_MINGW_DIR:-} ]]; then
  fetch "https://github.com/mstorsjo/llvm-mingw/releases/download/$llvm_version/$llvm_dir.tar.xz" \
    "$work/$llvm_dir.tar.xz" e7a15a49a2ea95e9f3d8a9d0cfabe5052a4b10fb4777cc54de5a8c27b64bb701
  [[ -x "$work/$llvm_dir/bin/aarch64-w64-mingw32-clang" ]] || tar -xJf "$work/$llvm_dir.tar.xz" -C "$work"
  LLVM_MINGW_DIR="$work/$llvm_dir"
fi
LLVM_MINGW_DIR=$(cd "$LLVM_MINGW_DIR" && pwd)
export PATH="$LLVM_MINGW_DIR/bin:$PATH"

sdl3="SDL3-$sdl3_version"
compat="sdl2-compat-$compat_version"
fetch "https://github.com/libsdl-org/SDL/releases/download/release-$sdl3_version/$sdl3.tar.gz" \
  "$work/$sdl3.tar.gz" ee712dbe6a89bb140bbfc2ce72358fb5ee5cc2240abeabd54855012db30b3864
fetch "https://github.com/libsdl-org/sdl2-compat/releases/download/release-$compat_version/$compat.tar.gz" \
  "$work/$compat.tar.gz" ec68abde77e2e459c8abc4f9587b8976b5d2a657b2bfda2fb3a079b0f8924588
[[ -f "$work/$sdl3/CMakeLists.txt" ]] || tar -xzf "$work/$sdl3.tar.gz" -C "$work"
[[ -f "$work/$compat/CMakeLists.txt" ]] || tar -xzf "$work/$compat.tar.gz" -C "$work"

toolchain="$repo/cmake/windows-arm64-llvm-mingw.cmake"
jobs=${CMAKE_BUILD_PARALLEL_LEVEL:-$(nproc)}
cmake -S "$work/$sdl3" -B "$work/sdl3-win-build" -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$toolchain" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$work/sdl3-win" \
  -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_CCACHE=OFF
cmake --build "$work/sdl3-win-build" --parallel "$jobs"
cmake --install "$work/sdl3-win-build"

# sdl2-compat links with -nostdlib under MinGW and adds the compiler-rt
# archive for x86/x64 only. Its ARM64 build also needs __chkstk.
builtins=$(aarch64-w64-mingw32-clang --print-libgcc-file-name)
cmake -S "$work/$compat" -B "$work/sdl-compat-win-build" -G Ninja \
  -DCMAKE_TOOLCHAIN_FILE="$toolchain" -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_PREFIX_PATH="$work/sdl3-win" -DCMAKE_INSTALL_PREFIX="$work/sdl-compat-win" \
  -DSDL2COMPAT_TESTS=OFF \
  -DCMAKE_C_STANDARD_LIBRARIES="-lkernel32 -luser32 -lgdi32 -lwinspool -lshell32 -lole32 -loleaut32 -luuid -lcomdlg32 -ladvapi32 \"$builtins\""
cmake --build "$work/sdl-compat-win-build" --parallel "$jobs"
cmake --install "$work/sdl-compat-win-build"

cd "$repo"
cmake --preset windows-arm64 \
  -DSDL2_DIR="$work/sdl-compat-win/lib/cmake/SDL2" \
  -DDSPERATE_VULKAN_INCLUDE="$work/$sdl3/src/video/khronos" \
  -DDSPERATE_JIT=ON -DDSPERATE_NEON=ON -DDSPERATE_VULKAN=ON -DDSPERATE_SDL=ON \
  -DDSPERATE_TESTS=ON -DDSPERATE_HEADLESS=ON
cmake --build --preset windows-arm64 --parallel "$jobs"

build="$repo/build/windows-arm64"
stage=$(mktemp -d "$work/package.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
package="$stage/dsperate-windows-arm64"
tests="$stage/tests"
mkdir -p "$package" "$tests"

runtime="$LLVM_MINGW_DIR/aarch64-w64-mingw32/bin"
cp "$build/src/frontend/sdl/dsperate.exe" "$package"
cp "$work/sdl-compat-win/bin/SDL2.dll" "$work/sdl3-win/bin/SDL3.dll" \
   "$runtime/libc++.dll" "$runtime/libunwind.dll" "$package"
cp "$repo/LICENSE" "$package/LICENSE-DSperate.txt"
cp "$work/$sdl3/LICENSE.txt" "$package/LICENSE-SDL3.txt"
cp "$work/$compat/LICENSE.txt" "$package/LICENSE-sdl2-compat.txt"
cp "$LLVM_MINGW_DIR/LICENSE.TXT" "$package/LICENSE-llvm-mingw.txt"

cp "$package"/*.exe "$package"/*.dll "$build/src/frontend/headless/dsperate-headless.exe" \
   "$build"/tests/test_*.exe "$tests"
python3 "$repo/tools/windows/verify-arm64.py" "$tests"

# Materialize the project's own synthetic test ROM used in state_roundtrip.
python3 - "$repo/tests/wiretest_rom.inc" "$tests/wiretest.nds" <<'PY'
import re
import struct
import sys
from pathlib import Path

lines = Path(sys.argv[1]).read_text().splitlines()
data = bytes(int(octet, 16) for line in lines if not line.startswith("//")
             for octet in re.findall(r"0x([0-9a-fA-F]{2})", line))
arm9, _, _, size, arm7 = struct.unpack_from("<IIIII", data, 0x20)
assert len(data) == 0x200 + size
rom = bytearray(0x20000)
rom[:0x200] = data[:0x200]
rom[arm9:arm9 + size] = data[0x200:]
struct.pack_into("<I", rom, arm7, 0xEAFFFFFE)
Path(sys.argv[2]).write_bytes(rom)
PY

(cd "$stage" && zip -qr dsperate-windows-arm64.zip dsperate-windows-arm64)
(cd "$tests" && zip -q "$stage/windows-arm64-tests.zip" ./*)
mv "$stage/dsperate-windows-arm64.zip" "$stage/windows-arm64-tests.zip" "$work/"
printf '%s\n' "$work/dsperate-windows-arm64.zip"
