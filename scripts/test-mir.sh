#!/usr/bin/env bash
# These fixtures exercise the translator with real, unproved Rattle archives.
set -euo pipefail
cd "$(dirname "$0")/.."
bazel build --output_groups=default //mir2c:mir2c //tests/mir:counts //tests/mir:bytes //tests/mir:floats \
    //tests/mir:wrapping //tests/mir:tagged //tests/mir:collision \
    //tests/mir:size //tests/mir:shifts //tests/mir:layout //tests/mir:float_body //tests/mir:div \
    //tests/mir:neg
mkdir -p build
out=$(mktemp -d build/mir.XXXXXX)
bin=bazel-bin/mir2c/mir2c
archives=bazel-bin/tests/mir
core=bazel-bin/external/rattle+/library/core/core.rtb
alloc=bazel-bin/external/rattle+/library/alloc/alloc.rtb
for ext in h c; do
    "$bin" "$archives/counts.rtb" --symbols "$core" --symbols "$alloc" \
        --header 2counts.h "--emit-$ext" > "$out/2counts.$ext"
done
"${CC:-cc}" -std=c11 -Wall -Wextra -Werror -Wpedantic -Wcast-qual -O2 -I "$out" \
    "$out/2counts.c" tests/mir/counts.c -o "$out/counts"
"$out/counts"
# Unary negation (UnaryOp::Neg) and --freestanding portable header emission
for ext in h c; do
    "$bin" "$archives/neg.rtb" --symbols "$core" --symbols "$alloc" \
        --header neg.h --freestanding "--emit-$ext" > "$out/neg.$ext"
done
grep -F "SIZE_MAX != UINT32_MAX" "$out/neg.h"
if grep -F "stdlib.h" "$out/neg.h"; then exit 1; fi
if grep -F "stdlib.h" "$out/neg.c"; then exit 1; fi
"${CC:-cc}" -std=c11 -Wall -Wextra -Werror -Wpedantic -Wcast-qual -O2 -I "$out" \
    "$out/neg.c" tests/mir/neg.c -o "$out/neg"
"$out/neg"
# --freestanding must reject heap-allocated Vec
for ext in h c; do
    if "$bin" "$archives/bytes.rtb" --symbols "$core" --symbols "$alloc" \
        --freestanding "--emit-$ext" > "$out/output" 2> "$out/diagnostic"; then
        echo "Unexpected --freestanding success for bytes (--emit-$ext)" >&2
        exit 1
    fi
    test ! -s "$out/output"
    grep -F "freestanding mode does not support heap-allocated Vec" "$out/diagnostic"
done
# Punctuation in a filename must not hide a second API. Both crates use Vec<u8>.
for ext in h c; do
    "$bin" "$archives/counts.rtb" --symbols "$core" --symbols "$alloc" \
        --header alpha-beta.h "--emit-$ext" > "$out/alpha-beta.$ext"
    "$bin" "$archives/bytes.rtb" --symbols "$core" --symbols "$alloc" \
        --header alpha_beta.h "--emit-$ext" > "$out/alpha_beta.$ext"
done
for order in NORMAL REVERSE; do
    "${CC:-cc}" -std=c11 -Wall -Wextra -Werror -Wpedantic -O2 -I "$out" "-D$order" \
        "$out/alpha-beta.c" "$out/alpha_beta.c" tests/mir/together.c -o "$out/together"
    "$out/together"
done
reject() {
    local fixture=$1 expected=$2 ext
    for ext in h c; do
        if "$bin" "$archives/$fixture.rtb" --symbols "$core" --symbols "$alloc" "--emit-$ext" > "$out/output" 2> "$out/diagnostic"; then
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
reject size "reserved or invalid C identifier"
reject div "reserved or invalid C identifier: div_t"
reject shifts "unsupported binary op"
reject float_body "unsupported"
reject layout "unsupported"

# Change one byte of the compiler ID without altering the archive layout.
cat "$archives/counts.rtb" > "$out/other.rtb"
printf '!' | dd of="$out/other.rtb" bs=1 seek=7 conv=notrunc status=none
if "$bin" "$archives/counts.rtb" --symbols "$out/other.rtb" --emit-h > "$out/output" 2> "$out/diagnostic"; then
    echo "Accepted mismatched dependency archive" >&2
    exit 1
fi
test ! -s "$out/output"
grep -F "compiler mismatch" "$out/diagnostic"
bash scripts/test-cli.sh
echo "MIR regression tests passed"
