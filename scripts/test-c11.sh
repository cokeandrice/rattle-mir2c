#!/usr/bin/env bash
# Run the checked-in example or test freshly emitted files in another directory.
set -euo pipefail
cd "$(dirname "$0")/.."
example=examples/fixed_geo
src=${1:-$example/generated}
mkdir -p build
flags=(-std=c11 -O2 -Wall -Wextra -Wpedantic -Werror -Wcast-qual)
if [[ ${SANITIZE:-0} == 1 ]]; then
    flags+=("-fsanitize=address,undefined" -fno-omit-frame-pointer -fno-sanitize-recover=all)
fi
"${CC:-cc}" "${flags[@]}" -I "$src" "$src/fixed_geo.c" "$example/tests/test_c11.c" -o build/test_fixed_geo
./build/test_fixed_geo
"${CC:-cc}" "${flags[@]}" -I "$src" "$example/tests/test_vec_limits.c" -o build/test_vec_limits
./build/test_vec_limits
tk=examples/track_kalman
"${CC:-cc}" "${flags[@]}" -I "$tk/generated" "$tk/generated/track_core.c" "$tk/tests/test_track_c11.c" -o build/test_track_c11
./build/test_track_c11
