#!/usr/bin/env bash
# Fast regression path. Use --proof to add the default Bazel proof build.
set -euo pipefail
cd "$(dirname "$0")/.."
if (( $# > 1 )) || [[ $# == 1 && $1 != --proof ]]; then
    echo "Usage: $0 [--proof]" >&2
    exit 2
fi
export SANITIZE=1
bash scripts/test-mir.sh
out=$(mktemp -d build/regression.XXXXXX)
scripts/mir2c translate examples/fixed_geo/src/lib.rt --name fixed_geo --out "$out/geo"
for ext in h c; do
    diff -u "examples/fixed_geo/generated/fixed_geo.$ext" "$out/geo/fixed_geo.$ext"
done
bash scripts/test-c11.sh "$out/geo"
# A header-only definition would pass normal C tests but break existing FFI.
"${CC:-cc}" -std=c11 -O2 -fPIC -shared "$out/geo/fixed_geo.c" -o "$out/libfixed_geo.so"
nm -D --defined-only "$out/libfixed_geo.so" > "$out/exports"
grep -E ' T rt_vec_fixed_geo_Point2D_free$' "$out/exports"
echo "Rebuilt the translator and checked fresh geometry C11 output"
if [[ ${1:-} == --proof ]]; then
    bash scripts/emit-fixed-geo.sh
    cmp bazel-bin/examples/fixed_geo/fixed_geo.rtb "$out/geo/fixed_geo.rtb"
    echo "Default geometry proof target and archive comparison passed"
fi
