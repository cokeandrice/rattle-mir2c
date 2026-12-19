# rattle-mir2c

Translate a small subset of [Rattle](https://github.com/anthropics/rattle) MIR body archives (`.rtb`) into C11. This independent experiment includes a fixed-point geometry kernel, its AnTT contracts and proofs, the generated C, and mobile build scripts.

**Start with the checked-in example.** You only need a 64-bit C toolchain. A Rattle compiler is required to verify new source or create new MIR archives.

```sh
bash scripts/test-c11.sh
# With GCC or Clang and sanitizer libraries installed
SANITIZE=1 CC=gcc bash scripts/test-c11.sh
```

The driver prints `fixed_geo C11 tests passed`. It checks coordinate extremes, first-index tie breaking, inclusive radius thresholds, invalid input handling in the wrappers, and vector growth and cleanup.

On Windows, run in an x64 Visual Studio Developer Command Prompt.

```bat
cd examples\fixed_geo
cl /nologo /std:c11 /W4 /WX /O2 /Igenerated generated\fixed_geo.c tests\test_c11.c /Fe:test.exe
test.exe
```

For coding agents, start with [AGENTS.md](AGENTS.md). To reuse the [Agent Skill](skills/rattle-mir2c/SKILL.md) in other projects, copy the entire `skills/rattle-mir2c` folder into your agent's skills directory. Keep the project checkout available for its build scripts.

If you received the **Linux demo bundle**, unpack it on x86-64 Linux with AVX2, enter its directory and run `bash scripts/run-demo.sh`. It includes the CLI and three trusted example archives so you can regenerate and compare the C without building Rattle. To make that bundle yourself, run `bash scripts/package-demo.sh` after the Linux regeneration checks below.

## What the example proves

[The Rattle source](examples/fixed_geo/src/lib.rt) states bounds on absolute difference, an in-bounds result for a nonempty nearest-point search, and the exact suffix returned by a vector copy. See the [specs](examples/fixed_geo/specs/Lib.antt) and [loop invariants](examples/fixed_geo/proofs/Invariants.antt). Nearest-point optimality and first-index tie breaking have tests but no corresponding postcondition.

The proof boundary is the Rattle MIR. This translator is built with `proved = False`. It reads archives without checking their proofs. The lowering, C runtime helpers, C compiler, target ABI and callers are trusted. Use trusted inputs only and review the [audit notes](docs/AUDIT.md) and [upstream limitations](https://github.com/anthropics/rattle#security-considerations) before experimenting. This is research software.

### Calling from C

The [checked wrappers](examples/fixed_geo/fixed_geo_checked.h) validate path lengths and coordinate values before calling the [raw functions](examples/fixed_geo/generated/fixed_geo.h). Include both `examples/fixed_geo` and `examples/fixed_geo/generated` on the include path.

```c
#include "fixed_geo_checked.h"

int main(void) {
    const fixed_geo_Point2D path[] = { { 0, 0 }, { 10, 5 } };
    const fixed_geo_Point2D query = { 9, 5 };
    size_t nearest;
    if (!fixed_geo_try_nearest_index(query, path, 2, &nearest)) return 1;
    return nearest == 1 ? 0 : 2;
}
```

- Coordinates are signed integer micro-units. Every coordinate passed to distance or search functions must be in **[−180000000, 180000000]**. Radius thresholds are squared distances.
- Both raw searches require a nonempty path. The caller owns each input buffer and must provide the stated number of live, aligned, readable points. A wrapper cannot check the memory behind a pointer.
- `fixed_geo_slice_suffix` allows an empty input and returns an owned vector. Call `rt_vec_fixed_geo_Point2D_free(&result)` once per allocation. Allocation failure or unrepresentable capacity aborts.

## Regenerate on Linux

Use x86-64 Linux with AVX2 and [Rattle's prerequisites](https://github.com/anthropics/rattle/blob/3237c1496bb7566637d2bacf51c67d8c984d4e56/rattle/README.md#building-from-source). The expected layout is sibling checkouts `rattle-mir2c/` and `rattle/rattle/build/rattle`. For other layouts change the local override in [MODULE.bazel](MODULE.bazel).

**Already bootstrapped?** From this repository's root, with Bazelisk installed as `bazel`, run the following.

```sh
bash scripts/emit-fixed-geo.sh
bash scripts/test-mir.sh
# Optional, independent Rust mirror
cargo test --offline --manifest-path examples/fixed_geo/Cargo.toml
```

The first script builds the translator and the proved example, checks for proof artifacts, emits into a fresh directory under `build/`, runs the C tests and diffs the results against the checked-in pair. A difference returns nonzero and leaves both versions available for review. The second script compiles deliberately unproved regression fixtures.

**Starting from scratch?** Install Git, GCC, GNU coreutils, Bash 4.4+, rustup with Cargo, and Bazelisk first. Run this once from the repository root on a Linux machine with 32 GiB RAM. Budget several hours for the initial compiler bootstrap.

```sh
bash scripts/bootstrap-rattle-cloud.sh --workdir "$(dirname "$PWD")"
```

The script pins upstream revision `3237c1496bb7566637d2bacf51c67d8c984d4e56`, reuses an existing compiler at that checkout and logs beside the upstream directory. The optional `--poweroff` shuts down the machine after success. The bootstrap does not change your cloud resources or install system packages.

## Use the CLI

```text
mir2c <crate.rtb> [--dump | --emit-h | --emit-c] [--symbols <dep.rtb>]... [--header <basename.h>]
```

The default `--dump` prints the archive's declarations and structured MIR. Repeat `--symbols` for matching dependencies. Use the same simple header basename for both emit modes. See [the lowering guide](docs/MIR_TO_C11_SPEC.md) for a complete command, archive decoding and supported cases.

## Package the C example

On Windows, set `ANDROID_NDK_HOME` to the NDK root or supply `-NdkPath`. The script builds Android API 24 libraries for arm64-v8a and x86_64 under `build/android-jniLibs` and checks the [ELF segment alignment](https://developer.android.com/guide/practices/page-sizes). The libraries export C symbols. An app still needs its own JNI or FFI binding.

```powershell
.\scripts\build-android-ndk.ps1 -ModuleName fixed_geo -Sources examples/fixed_geo/generated/fixed_geo.c -IncludeDir examples/fixed_geo/generated
```

On macOS with Xcode and the iOS SDKs, build an arm64 device library and a universal simulator library. The XCFramework contains headers and a module map for Swift. Use a new output directory for subsequent builds.

```sh
src=examples/fixed_geo/generated
bash scripts/build-ios-xcframework.sh fixed_geo "$src/fixed_geo.c" "$src" build/ios examples/fixed_geo/fixed_geo_checked.h
```

The [CI workflow](.github/workflows/ci.yml) exercises the checked-in C, Rust mirror and packaging scripts. The Linux Rattle checks above run separately.

## License

[Apache-2.0](LICENSE).
