#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check PE machine types and direct/imported runtime DLL closure."""
import re
import subprocess
import sys
from pathlib import Path

folder = Path(sys.argv[1])
images = sorted(p for p in folder.iterdir() if p.suffix.lower() in {".exe", ".dll"})
local = {p.name.lower() for p in images}
system = {
    "advapi32.dll", "comdlg32.dll", "gdi32.dll", "imm32.dll", "kernel32.dll",
    "ntdll.dll", "ole32.dll", "oleaut32.dll", "setupapi.dll", "shell32.dll",
    "user32.dll", "version.dll", "winmm.dll", "winspool.drv",
}
required = {"dsperate.exe", "sdl2.dll", "sdl3.dll", "libc++.dll", "libunwind.dll"}
if not required <= local:
    raise SystemExit(f"Missing Windows runtime files: {sorted(required - local)}")

for image in images:
    info = subprocess.check_output(
        ["llvm-readobj", "--file-headers", "--coff-imports", str(image)], text=True
    )
    if "Machine: IMAGE_FILE_MACHINE_ARM64" not in info:
        raise SystemExit(f"{image.name} is not ARM64")
    for dependency in re.findall(r"^  Name: (.*\.dll|.*\.drv)$", info, flags=re.M | re.I):
        name = dependency.lower()
        if name not in local and name not in system and not name.startswith(("api-ms-win-", "ext-ms-win-")):
            raise SystemExit(f"{image.name} needs missing DLL {dependency}")
print(f"Verified {len(images)} ARM64 PE images and their imported DLLs")
