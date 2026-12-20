# rattle-mir2c

[![CI](https://github.com/cokeandrice/rattle-mir2c/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/cokeandrice/rattle-mir2c/actions/workflows/ci.yml)
[Preview downloads](https://github.com/cokeandrice/rattle-mir2c/releases/tag/v0.2.0-preview.2) · [Offline development kit](#translate-source-offline) · [Android sample](examples/android) · [Agent skill](skills/rattle-mir2c/SKILL.md) · [MIR to C11 guide](docs/MIR_TO_C11_SPEC.md)

Translate a small subset of [Rattle](https://github.com/anthropics/rattle) MIR body archives (`.rtb`) into C11. This independent experiment includes a fixed-point geometry kernel, its AnTT contracts and proofs, the generated C, and mobile build scripts.

## Try the example

**Start with the checked-in example.** You only need a 64-bit C toolchain. To translate your own Rattle source, use the [prebuilt development kit](#translate-source-offline) or a local Rattle compiler.

```sh
git clone https://github.com/cokeandrice/rattle-mir2c.git
cd rattle-mir2c
bash scripts/test-c11.sh
# With GCC or Clang and sanitizer libraries installed
SANITIZE=1 CC=gcc bash scripts/test-c11.sh
```

The driver prints `fixed_geo C11 tests passed` and runs the [track_kalman](examples/track_kalman) fixed-point GPS Kalman, orthogonal segment projection, hysteresis snap, and low-speed heading-lock tests. It checks coordinate extremes, first-index tie breaking, inclusive radius thresholds, invalid input handling in the wrappers, and vector growth and cleanup.

On Windows, run in an x64 Visual Studio Developer Command Prompt.

```bat
cd examples\fixed_geo
cl /nologo /std:c11 /W4 /WX /O2 /Igenerated generated\fixed_geo.c tests\test_c11.c /Fe:test.exe
test.exe
```

**Regenerate the C without building Rattle.** Download the [Linux demo and SHA256SUMS](https://github.com/cokeandrice/rattle-mir2c/releases) into an empty directory on x86-64 Linux with AVX2, Bash, Python 3.9+ and a C compiler. Run these commands there.

```sh
grep '  rattle-mir2c-linux-x86_64\.tar\.gz$' SHA256SUMS | sha256sum --check - &&
  tar -xzf rattle-mir2c-linux-x86_64.tar.gz &&
  cd rattle-mir2c-linux-x86_64 &&
  bash scripts/run-demo.sh
```

The demo dumps the supplied MIR, regenerates both C files, checks them byte for byte and runs the C tests. Use only trusted archives. To make a bundle yourself, run `bash scripts/package-demo.sh` after the Linux regeneration checks below.

## Translate source offline

The [Linux development kit](https://github.com/cokeandrice/rattle-mir2c/releases) includes the prebuilt Rattle compiler, matching core and std interfaces, MIR translator and example. On x86-64 Linux with AVX2, Python 3.9+ and GNU coreutils, put the development kit archive and release `SHA256SUMS` in a new directory. The following commands need no network access, Bazel or Rust.

```sh
set -eu
grep '  rattle-mir2c-dev-linux-x86_64\.tar\.gz$' SHA256SUMS | sha256sum --check -
tar -xzf rattle-mir2c-dev-linux-x86_64.tar.gz
cd rattle-mir2c-dev-linux-x86_64
sha256sum --check --quiet SHA256SUMS
./mir2c translate bytes.rt --out generated
```

Try changing `bytes.rt` or pass your own trusted `.rt` root file. The output includes a new MIR archive, C header and source. Use `--name my_kernel` to specify the crate name. This path uses the compiler's `bodies` step with core and std as direct dependencies. It skips AnTT proof checking. Use the full Bazel workflow for other dependencies or to check proofs. The smaller demo bundle accepts existing `.rtb` inputs only.

To package the kit from a built checkout, run `bash scripts/package-demo.sh --dev`. It checks the compiler, interfaces and symbols against [the pinned hashes](scripts/toolchain.sha256) and verifies that compiling the example produces the same MIR as the proved build.

## For coding agents

Use the [rattle-mir2c skill](skills/rattle-mir2c/SKILL.md) to inspect a Rattle `.rtb`, translate a supported integer kernel, or package the example for Android or iOS. To reuse it in another project, copy the entire `skills/rattle-mir2c` folder into your agent's skills directory. Keep this checkout available for the build scripts.

Start with [AGENTS.md](AGENTS.md) for test commands or [llms.txt](llms.txt) for a short index. A first task to try is “Run the checked-in C11 tests, then trace the nearest-point search from its AnTT contract to the generated C. Which properties are covered only by tests?”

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

For a single regression command, run `bash scripts/test-translator.sh`. This rebuilds the emitter, runs real MIR fixtures, creates fresh geometry C from source, compares it with the checked-in pair, runs sanitizers and checks that the struct vector release function remains exported. It needs Python 3.9+, GNU binutils and a C compiler with ASan and UBSan. Add `--proof` to also run the default Bazel proof build and compare the resulting geometry archive with the direct compiler output.

**Using the prebuilt compiler with Bazel?** Install Git, GCC, Python 3.9+, GNU coreutils, Bash 4.4+ and Bazelisk as `bazel`. From the repository root, point the setup script at the extracted development kit. It fetches the pinned upstream sources into the sibling `rattle` directory, checks the kit against the repository's hashes and installs the compiler. It refuses to overwrite a different compiler. Run the regeneration commands above afterwards. The first proof build still takes time and disk space.

```sh
bash scripts/bootstrap-rattle-cloud.sh --workdir "$(dirname "$PWD")" --prebuilt /path/to/rattle-mir2c-dev-linux-x86_64
```

**Starting from scratch?** Install the same tools plus rustup with Cargo. Run this once from the repository root on a Linux machine with 32 GiB RAM. Budget several hours for the initial compiler bootstrap.

```sh
bash scripts/bootstrap-rattle-cloud.sh --workdir "$(dirname "$PWD")"
```

The script pins upstream revision `3237c1496bb7566637d2bacf51c67d8c984d4e56`, reuses an existing compiler at that checkout and logs beside the upstream directory. The optional `--poweroff` shuts down the machine after success. The bootstrap does not change your cloud resources or install system packages.

## Use the CLI

From the Linux bundle, translate your own compatible, trusted archive in one command. Use a new output directory. In a built checkout use `./scripts/mir2c` in place of `./mir2c`.

```sh
./mir2c translate my_kernel.rtb --out generated
# Optional compatibility check for agents
./mir2c check my_kernel.rtb --json
```

The wrapper stages both emissions before publishing `generated/my_kernel.h` and `generated/my_kernel.c`. Choose a different filename stem with `--name`. The default dependencies are the bundle's or checkout's core and alloc. To replace them, supply both `--symbols path/to/core.rtb --symbols path/to/alloc.rtb`. Use matching compiler builds. The check runs both emissions and discards the outputs. It does not compile the C or verify proofs.

For either subcommand, `--json` returns `{"ok":true,"files":[...]}` on success or `{"ok":false,"error":"..."}` on a translation failure. Check the exit code first. CLI usage errors print help on stderr. The original native interface remains available.

```text
mir2c <crate.rtb> [--dump | --emit-h | --emit-c] [--freestanding] [--symbols <dep.rtb>]... [--header <basename.h>]
```

Pass `--freestanding` to emit portable 32/64-bit headers without `<stdlib.h>` for `wasm32` or embedded targets (rejects heap-allocated `Vec`). See [scripts/build-wasm32.sh](scripts/build-wasm32.sh) and [scripts/build-wasm32.ps1](scripts/build-wasm32.ps1) for compiling kernels directly to WebAssembly.

The default `--dump` prints the archive's declarations and structured MIR. Repeat `--symbols` for matching dependencies. Use the same simple header basename for both emit modes. See [the lowering guide](docs/MIR_TO_C11_SPEC.md) for a complete command, archive decoding, supported cases and [linking multiple kernels](docs/MIR_TO_C11_SPEC.md#link-multiple-kernels).

## Package the C example

**Android apps.** The [Kotlin sample and reusable AAR](examples/android) include a JNI adapter for nearest-point queries on ARM64 and x86_64, API 24 and newer. Add `fixed-geo-release.aar` to your app or build it and the demo together with the Android SDK.

```sh
examples/android/gradlew -p examples/android :fixed-geo:assembleRelease :demo:assembleDebug
```

**Raw Android libraries.** For your own JNI or FFI bindings on Windows, set `ANDROID_NDK_HOME` to the NDK root or supply `-NdkPath`. The script builds Android API 24 libraries for arm64-v8a and x86_64 under `build/android-jniLibs` and checks the [ELF segment alignment](https://developer.android.com/guide/practices/page-sizes).

```powershell
.\scripts\build-android-ndk.ps1 -ModuleName fixed_geo -Sources examples/fixed_geo/generated/fixed_geo.c -IncludeDir examples/fixed_geo/generated
```

On macOS with Xcode and the iOS SDKs, build an arm64 device library and a universal simulator library. The XCFramework contains headers and a module map for Swift. Use a new output directory for subsequent builds.

```sh
src=examples/fixed_geo/generated
bash scripts/build-ios-xcframework.sh fixed_geo "$src/fixed_geo.c" "$src" build/ios examples/fixed_geo/fixed_geo_checked.h
```

The [CI workflow](.github/workflows/ci.yml) runs the translator regression suite on pushes and pull requests. It verifies the pinned development kit, uses its Rattle compiler and builds the translator from the checked-out source. Select the proof option in a manual workflow run to also check the default geometry proof target. The other jobs test the checked-in C, Rust mirror and packaging scripts. Xcode links a Swift caller against the device and both simulator architectures. Android CI tests the standalone AAR in an x86_64 emulator. Physical ARM64 execution remains unverified.

## License

[Apache-2.0](LICENSE).
