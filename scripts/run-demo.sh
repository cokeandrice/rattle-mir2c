#!/usr/bin/env bash
# Entry point for the prebuilt Linux example bundle.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
out=$(mktemp -d build/demo.XXXXXX)
./mir2c fixed_geo.rtb --dump > "$out/mir.txt"
for ext in h c; do
    ./mir2c fixed_geo.rtb --symbols core.rtb --symbols alloc.rtb \
        --header fixed_geo.h "--emit-$ext" > "$out/fixed_geo.$ext"
    cmp "examples/fixed_geo/generated/fixed_geo.$ext" "$out/fixed_geo.$ext"
done
bash scripts/test-c11.sh "$out"
echo "MIR dump and matching C files are in $out"
