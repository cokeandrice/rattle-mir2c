#!/usr/bin/env bash
# Expects the targets built by test-mir.sh. Optionally exercise a packaged CLI.
set -euo pipefail
cd "$(dirname "$0")/.."
cli=$(realpath "${1:-scripts/mir2c}")
archives=$PWD/bazel-bin/tests/mir
lib=$PWD/bazel-bin/external/rattle+/library
mkdir -p build
out=$(mktemp -d "$PWD/build/cli.XXXXXX")
cd "$out"
cp "$archives/bytes.rtb" "one byte.rtb"
"$cli" check "$archives/counts.rtb" --json > result.json
python3 -c 'import json; assert json.load(open("result.json")) == {"ok": True, "files": []}'
"$cli" translate "one byte.rtb" --name custom --out "with spaces" --json > result.json
python3 -c 'import json; assert json.load(open("result.json")) == {"ok": True, "files": ["with spaces/custom.h", "with spaces/custom.c"]}'
for ext in h c; do
    "$cli" "$archives/bytes.rtb" --symbols "$lib/core/core.rtb" --symbols "$lib/alloc/alloc.rtb" \
        --header custom.h "--emit-$ext" > "expected.$ext"
    cmp "expected.$ext" "with spaces/custom.$ext"
done
"$cli" translate "$archives/counts.rtb" --out generated \
    --symbols "$lib/core/core.rtb" --symbols "$lib/alloc/alloc.rtb"
test -s generated/counts.h
test -s generated/counts.c
cat > caller.c <<'C'
#include "custom.h"
#include "counts.h"
#include <assert.h>
int main(void) {
    rt_Vec_uint8_t v = bytes_one(128);
    assert(v.len == 1 && counts_leading(v.ptr[0]) == 0);
    rt_vec_uint8_t_free(&v);
    return 0;
}
C
"${CC:-cc}" -std=c11 -Wall -Wextra -Werror -Wpedantic -I "with spaces" -I generated \
    "with spaces/custom.c" generated/counts.c caller.c -o caller
./caller
reject() {
    if "$cli" "$@" > result.txt 2> error.txt; then
        echo "Unexpected success: $*" >&2
        exit 1
    fi
    test ! -s result.txt
    test -s error.txt
}
reject translate "$archives/bytes.rtb" --out "with spaces"
cmp expected.c "with spaces/custom.c"
cmp expected.h "with spaces/custom.h"
reject translate "$archives/bytes.rtb" --out rejected --name ../escape
reject translate "$archives/floats.rtb" --out rejected
reject translate "$archives/bytes.rtb" --out rejected --symbols missing.rtb
test ! -e rejected
test ! -e escape.c
if "$cli" check "$archives/tagged.rtb" --json > result.json; then exit 1; fi
python3 -c 'import json; r=json.load(open("result.json")); assert r["ok"] is False and "single-variant" in r["error"]'

# Inject a source-only failure after the header has been written to staging.
mkdir -p interrupted/libexec
cp "$cli" interrupted/mir2c
cat > interrupted/libexec/mir2c <<'SH'
#!/usr/bin/env bash
if [[ ${!#} == --emit-h ]]; then echo header; exit 0; fi
echo "second emission failed" >&2
exit 1
SH
chmod +x interrupted/libexec/mir2c
if interrupted/mir2c translate x.rtb --out partial 2> error.txt; then exit 1; fi
grep -q 'second emission failed' error.txt
test ! -e partial

if [[ $# == 0 || -x $(dirname "$cli")/libexec/rattle ]]; then
    inputs=../../tests/mir
    "$cli" translate "$inputs/bytes.rt" --out compiled
    cmp "$archives/bytes.rtb" compiled/bytes.rtb
    "$cli" check "$inputs/counts.rt" --json > result.json
    python3 -c 'import json; assert json.load(open("result.json"))["ok"] is True'
    reject translate "$inputs/tagged.rt" --out rejected
    printf 'invalid source\n' > invalid.rt
    reject translate invalid.rt --out rejected
    test ! -e rejected
else
    reject translate ../../tests/mir/bytes.rt --out rejected
    grep -q 'development kit' error.txt
fi
echo "One-command translation tests passed"
