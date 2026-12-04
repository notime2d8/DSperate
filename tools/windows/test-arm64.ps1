# SPDX-License-Identifier: GPL-3.0-or-later
param([Parameter(Mandatory)][string]$Directory)

$ErrorActionPreference = 'Stop'
$env:DS_FASTMEM = '1'
$env:DS_JIT_WARM = '1'
$env:DS_TIMING_SHARE = '1'

function Invoke-Test([string]$Executable, [string[]]$Arguments = @()) {
    Write-Host "Running $Executable $Arguments"
    & $Executable @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Executable exited with code $LASTEXITCODE"
    }
}

Push-Location $Directory
try {
    $tests = @(Get-ChildItem -File -Filter 'test_*.exe' | Sort-Object Name)
    if ($tests.Count -eq 0) { throw 'No test binaries in the archive' }
    foreach ($required in 'test_jit.exe', 'test_fastmem.exe', 'test_timing_share.exe', 'test_input.exe') {
        if (-not (Test-Path $required)) { throw "Missing required test $required" }
    }
    foreach ($test in $tests) {
        Invoke-Test $test.FullName
    }

    $env:DS_FASTMEM_VERIFY = '1'
    Invoke-Test '.\dsperate-headless.exe' @('wiretest.nds', '--frames', '90')

    # Exercise the SDL startup, Unicode command line, ROM and both CPU modes
    # without requiring a GPU or speakers on the hosted runner.
    $env:SDL_VIDEODRIVER = 'dummy'
    $env:SDL_VIDEO_DRIVER = 'dummy'
    $rom = "wire test $([char]0x96EA).nds"
    Copy-Item wiretest.nds $rom
    Invoke-Test '.\dsperate.exe' @('--write-config', 'smoke.ini')
    $common = @('--config', 'smoke.ini', '--renderer', 'software', '--no-audio', '--no-mic',
                '--frames', '90', $rom)
    Invoke-Test '.\dsperate.exe' ($common + '--interp')
    Invoke-Test '.\dsperate.exe' $common
}
finally {
    Pop-Location
}
