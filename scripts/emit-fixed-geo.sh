#!/usr/bin/env bash
# Run from a Rattle-capable checkout. Never replace checked-in files implicitly.
set -euo pipefail
cd "$(dirname "$0")/.."
# Override a user bazelrc selecting only "code". Old proof artifacts can still
# be present in bazel-bin after a code-only build.
bazel build --output_groups=default //mir2c:mir2c //examples/fixed_geo:fixed_geo
lib=bazel-bin/external/rattle+/library
geo=bazel-bin/examples/fixed_geo/fixed_geo
if [[ ! -s "$geo.theorem" || ! -s "$geo.typing" ]]; then
    echo "Missing fixed_geo proof artifacts. Build with the default output groups." >&2
    exit 1
fi
mkdir -p build
out=$(mktemp -d build/fixed_geo.XXXXXX)
for ext in h c; do
    bazel-bin/mir2c/mir2c "$geo.rtb" --symbols "$lib/core/core.rtb" \
        --symbols "$lib/alloc/alloc.rtb" --header fixed_geo.h "--emit-$ext" > "$out/fixed_geo.$ext"
done
bash scripts/test-c11.sh "$out"
echo "Tested fresh output in $out"
for ext in h c; do
    diff -u "examples/fixed_geo/generated/fixed_geo.$ext" "$out/fixed_geo.$ext"
done
