#!/usr/bin/env bash
# Compile a freestanding rattle-mir2c kernel (and optional export wrapper) to wasm32.
set -euo pipefail

if (( $# < 4 || $# > 5 )); then
    echo "Usage: $0 <module_name> <kernel.c> <exports.c> <include_dir> [out_dir]" >&2
    exit 2
fi

module_name=$1
kernel_c=$2
exports_c=$3
include_dir=$4
out_dir=${5:-build/wasm32}
cc_bin=${CC:-clang}

mkdir -p "$out_dir"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

# Stage sources and headers together so quoted #include resolves to the staged 32-bit-safe header first
for hdr in "$include_dir"/*.h; do
    base=$(basename "$hdr")
    sed 's/#if SIZE_MAX != UINT64_MAX || PTRDIFF_MAX != INT64_MAX/#if SIZE_MAX != UINT64_MAX \&\& SIZE_MAX != UINT32_MAX/' "$hdr" > "$stage/$base"
done
staged_kernel="$stage/$(basename "$kernel_c")"
staged_exports="$stage/$(basename "$exports_c")"
cp "$kernel_c" "$staged_kernel"
cp "$exports_c" "$staged_exports"

cat > "$stage/stdlib.h" <<'EOF'
#ifndef MIR2C_FREESTANDING_STDLIB_H
#define MIR2C_FREESTANDING_STDLIB_H
#include <stddef.h>
static inline void abort(void) { __builtin_trap(); }
static inline void free(void *p) { (void)p; }
static inline void *realloc(void *p, size_t n) { (void)p; (void)n; __builtin_trap(); }
#endif
EOF

out_wasm="$out_dir/$module_name.wasm"
"$cc_bin" --target=wasm32 -std=c11 -O2 -nostdlib -fno-builtin -ffreestanding \
    -Wl,--no-entry -Wl,--export-dynamic -Wl,--gc-sections \
    -I "$stage" "$staged_kernel" "$staged_exports" -o "$out_wasm"
echo "Built $out_wasm ($(wc -c < "$out_wasm") bytes)"
