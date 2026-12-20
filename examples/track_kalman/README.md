# track_kalman — Fixed-Point GPS Kalman & Hysteresis Snap Showcase

A fixed-point GPS filtering and polyline track-snapping kernel authored in [Rattle](https://github.com/anthropics/rattle), verified with AnTT specs/invariants, and translated via `rattle-mir2c` into C11, Android JNI (16 KiB-aligned), and a freestanding ~4.6 KB WebAssembly module (`--gc-sections`).

## What is proved vs. tested

Consistent with [AGENTS.md](../../AGENTS.md):

- **AnTT specs & invariants ([src/lib.rt](src/lib.rt), [specs/Lib.antt](specs/Lib.antt), [proofs/Invariants.antt](proofs/Invariants.antt)):**
  - `slice_remaining_waypoints`: loop termination and suffix equality (`result ≡ drop skip waypoints.now`).
  - `nearest_point_index`: termination and strict bounds (`result < length track.now`).
  - `kalman_step`: `ValidFilterState` preservation (bounded microdegree lat/lng and velocity `[-10_000, +10_000] µdeg/s`).
  - `project_on_segment_micro` / `project_on_track_micro`: overflow-free projection bounds across `[-90°, +90°] × [-180°, +180°]` (including antipodal segments) and in-bounds segment index.
  - `wrap_heading_cdeg` / `smooth_heading_cdeg`: wraparound strictly inside `[0, 36_000)` centidegrees.
  - `track_step`: composed `ValidFilterState` and in-bounds `snapped_idx`.
- **Covered by C11 / WASM tests (not formal accuracy proofs):**
  - Numerical jitter damping, exact snap-in (`25 m`) / hold (`32 m`) / release (`48 m`) hysteresis behavior, `< 135 cm/s` low-speed heading lock, and antipodal runtime clamping in [tests/test_track_c11.c](tests/test_track_c11.c) and [wasm/test_wasm.mjs](wasm/test_wasm.mjs).

## Proof-friendly patterns demonstrated

1. **Flat scalar structs only** (`MicroPoint`, `FilterState`, `SegmentProjection`) for clean `rattle-mir2c` C11 lowering.
2. **Constant-divisor `dt_ms` buckets** (`2000`, `1000`, `500`, `250`, `100`) keep division linear for AnTT.
3. **Unsigned split-sign dot products** reuse bounded unsigned deltas (`abs_diff_bounded <= 360_000_000`) plus a scaled branch (`len_sq_u > 10^12`) to avoid 64-bit overflow on antipodal inputs.

## Build & test locally

### C11 host test (GCC / Clang with sanitizers)

```sh
cc -std=c11 -O2 -Wall -Wextra -Werror -fsanitize=address,undefined \
  -Iexamples/track_kalman/generated \
  examples/track_kalman/generated/track_core.c \
  examples/track_kalman/tests/test_track_c11.c -o build/test_track_c11
./build/test_track_c11
```

### Freestanding WebAssembly (`wasm32`)

```sh
# Linux / macOS
bash scripts/build-wasm32.sh track_core \
  examples/track_kalman/generated/track_core.c \
  examples/track_kalman/wasm/track_wasm_exports.c \
  examples/track_kalman/generated \
  build/wasm32
node examples/track_kalman/wasm/test_wasm.mjs build/wasm32/track_core.wasm
```

```powershell
# Windows (uses clang in PATH or Android NDK LLVM)
.\scripts\build-wasm32.ps1 -ModuleName track_core `
  -Sources examples\track_kalman\generated\track_core.c,examples\track_kalman\wasm\track_wasm_exports.c `
  -IncludeDir examples\track_kalman\generated
node examples\track_kalman\wasm\test_wasm.mjs build\wasm32\track_core.wasm
```

> Note: When building the checked-in 64-bit-guarded `track_core.h` for `wasm32`, `build-wasm32.{sh,ps1}` stages a temporary copy relaxing the `SIZE_MAX` guard and providing a freestanding `stdlib.h` stub for unused `Vec` symbols. Newly generated headers emitted with `mir2c --freestanding` compile natively on `wasm32` without any header adjustment.
