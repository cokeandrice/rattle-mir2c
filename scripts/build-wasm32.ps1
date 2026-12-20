param(
    [Parameter(Mandatory = $true)]
    [string[]]$Sources,

    [Parameter(Mandatory = $true)]
    [string]$IncludeDir,

    [ValidatePattern('^[A-Za-z_][A-Za-z0-9_]*$')]
    [string]$ModuleName = "rattle_kernel",
    [string]$OutDir = "build\wasm32",
    [string]$ClangPath = ""
)

$ErrorActionPreference = "Stop"

if ([string]::IsNullOrWhiteSpace($ClangPath)) {
    $cmd = Get-Command clang -ErrorAction SilentlyContinue
    if ($cmd) {
        $ClangPath = $cmd.Source
    } else {
        $ndkRoots = @(
            $env:ANDROID_NDK_HOME,
            "C:\Program Files (x86)\Android\AndroidNDK",
            "$env:LOCALAPPDATA\Android\Sdk\ndk"
        ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
        foreach ($root in $ndkRoots) {
            if (-not (Test-Path $root)) { continue }
            $direct = Join-Path $root "toolchains\llvm\prebuilt\windows-x86_64\bin\clang.exe"
            if (Test-Path $direct) {
                $ClangPath = $direct
                break
            }
            $latest = Get-ChildItem $root -Directory -ErrorAction SilentlyContinue | Sort-Object Name -Descending | Select-Object -First 1
            if ($latest) {
                $candidate = Join-Path $latest.FullName "toolchains\llvm\prebuilt\windows-x86_64\bin\clang.exe"
                if (Test-Path $candidate) {
                    $ClangPath = $candidate
                    break
                }
            }
        }
    }
}

if ([string]::IsNullOrWhiteSpace($ClangPath) -or -not (Test-Path $ClangPath)) {
    throw "Could not find clang with wasm32 support. Install LLVM/Clang or pass -ClangPath."
}

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$stage = Join-Path ([System.IO.Path]::GetTempPath()) ("mir2c-wasm32-" + [guid]::NewGuid().ToString("N"))
New-Item -ItemType Directory -Force -Path $stage | Out-Null

try {
    # Stage sources and headers together so quoted #include resolves to the staged 32-bit-safe header first
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    Get-ChildItem -Path $IncludeDir -Filter "*.h" | ForEach-Object {
        $content = [System.IO.File]::ReadAllText($_.FullName)
        $content = $content -replace '#if SIZE_MAX != UINT64_MAX \|\| PTRDIFF_MAX != INT64_MAX', '#if SIZE_MAX != UINT64_MAX && SIZE_MAX != UINT32_MAX'
        [System.IO.File]::WriteAllText((Join-Path $stage $_.Name), $content, $utf8NoBom)
    }
    $stagedSources = @()
    foreach ($src in $Sources) {
        $dest = Join-Path $stage (Split-Path $src -Leaf)
        Copy-Item $src $dest -Force
        $stagedSources += $dest
    }

    # Minimal freestanding stdlib.h stub strictly for unused Vec helper declarations in non-Vec wasm exports
    $stubStdlib = @'
#ifndef MIR2C_FREESTANDING_STDLIB_H
#define MIR2C_FREESTANDING_STDLIB_H
#include <stddef.h>
static inline void abort(void) { __builtin_trap(); }
static inline void free(void *p) { (void)p; }
static inline void *realloc(void *p, size_t n) { (void)p; (void)n; __builtin_trap(); }
#endif
'@
    [System.IO.File]::WriteAllText((Join-Path $stage "stdlib.h"), $stubStdlib, $utf8NoBom)

    $outWasm = Join-Path $OutDir "$ModuleName.wasm"
    Write-Host "Building $outWasm with $ClangPath..."
    & $ClangPath --target=wasm32 -std=c11 -O2 -nostdlib -fno-builtin -ffreestanding `
        "-Wl,--no-entry" "-Wl,--export-dynamic" "-Wl,--gc-sections" `
        -I $stage @stagedSources -o $outWasm
    if ($LASTEXITCODE -ne 0) {
        throw "clang wasm32 build failed (exit $LASTEXITCODE)"
    }
    $item = Get-Item $outWasm
    Write-Host "Built $($item.FullName) ($($item.Length) bytes)"
} finally {
    Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue
}
