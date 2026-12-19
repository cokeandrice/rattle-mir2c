#!/usr/bin/env bash
# Entry point for the prebuilt Linux example bundle.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
out=$(mktemp -d build/demo.XXXXXX)
./mir2c fixed_geo.rtb --dump > "$out/mir.txt"
./mir2c translate fixed_geo.rtb --out "$out/generated"
for ext in h c; do
    cmp "examples/fixed_geo/generated/fixed_geo.$ext" "$out/generated/fixed_geo.$ext"
done
bash scripts/test-c11.sh "$out/generated"
echo "MIR dump and matching C files are in $out"
