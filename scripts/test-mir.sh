#!/usr/bin/env bash
# These fixtures exercise the translator with real, unproved Rattle archives.
set -euo pipefail
cd "$(dirname "$0")/.."
bazel build //mir2c:mir2c //tests/mir:counts //tests/mir:floats \
    //tests/mir:wrapping //tests/mir:tagged //tests/mir:collision
mkdir -p build
out=$(mktemp -d build/mir.XXXXXX)
bin=bazel-bin/mir2c/mir2c
archives=bazel-bin/tests/mir
core=bazel-bin/external/rattle+/library/core/core.rtb
for ext in h c; do
    "$bin" "$archives/counts.rtb" --symbols "$core" --header 2counts.h "--emit-$ext" > "$out/2counts.$ext"
done
"${CC:-cc}" -std=c11 -Wall -Wextra -Werror -Wpedantic -O2 -I "$out" \
    "$out/2counts.c" tests/mir/counts.c -o "$out/counts"
"$out/counts"
reject() {
    local fixture=$1 expected=$2 ext
    for ext in h c; do
        if "$bin" "$archives/$fixture.rtb" --symbols "$core" "--emit-$ext" > "$out/output" 2> "$out/diagnostic"; then
            echo "Unexpected success for $fixture (--emit-$ext)" >&2
            exit 1
        fi
        test ! -s "$out/output"
        grep -F "$expected" "$out/diagnostic"
    done
}
reject floats "unsupported scalar or field type"
reject wrapping "unsupported external or skipped call"
reject tagged "single-variant type"
reject collision "identifier collision"
echo "MIR regression tests passed"
