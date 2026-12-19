---
name: rattle-mir2c
description: Use rattle-mir2c to inspect Rattle .rtb archives, translate integer kernels with AnTT contracts to C11, or test and package the fixed_geo example for Android or iOS.
---

For the prebuilt Linux demo bundle with `fixed_geo.rtb` and a `mir2c` executable, run `bash scripts/run-demo.sh` to regenerate and compare C without a bootstrap. Otherwise work from a rattle-mir2c checkout. Locate it by `mir2c/src/main.rt` and `scripts/emit-fixed-geo.sh` if the skill was installed separately.

For another trusted archive use `./mir2c check my_kernel.rtb --json` then `./mir2c translate my_kernel.rtb --out generated` from the bundle. Use `./scripts/mir2c` from a built checkout. Both commands require Python 3.9+. Use a new output directory. Check the exit status. If replacing the supplied dependencies, pass both `--symbols path/to/core.rtb` and `--symbols path/to/alloc.rtb` from the archive's compiler build. A successful check only means both emissions succeeded.

1. To try the output, run `bash scripts/test-c11.sh` with a 64-bit C compiler. Add `SANITIZE=1` for ASan and UBSan. No Rattle setup is needed for this path.
2. To regenerate, use an existing x86-64 Linux Rattle build. Check the local override in `MODULE.bazel` points to the inner `rattle/` directory containing `build/rattle`. Run `bash scripts/emit-fixed-geo.sh`. It builds the proof target and translator, tests a fresh pair under `build/`, and compares both files with the checked-in output.
3. For another crate, use `examples/fixed_geo` as the Bazel, source, specs and proofs template. Build the library target with default outputs. Inspect its archive with `bazel-bin/mir2c/mir2c path/to/crate.rtb --dump`. Pass matching `--symbols` archives for core and alloc to each emission. Reuse the same `--header name.h` for `--emit-h` and `--emit-c`. Redirect to fresh files, then check both exit statuses before compiling.
4. For decoder work follow `docs/MIR_TO_C11_SPEC.md`. Inspect arithmetic modes and exact symbols. Test rejected inputs with `bash scripts/test-mir.sh`. Unsupported operations can require a new lowering or a narrower source kernel.
5. For packaging use the platform scripts in the README. Validate each erased `requires` clause and caller-owned slice at the boundary. Release vectors with the matching generated free function.
6. For Android Kotlin or Java, start with `examples/android/README.md`. Build the standalone AAR and try `FixedGeo.nearestIndex` on 1 to 32 integer point pairs. Test the packaged artifact with `-PusePackagedAar` on an emulator or designated test device. Distinguish cross-compilation from an actual run and record the ABI tested.

In loop invariants, original arguments live under `now.args` and current locals under `now`. The product `×` is built in. Distinguish proved MIR contracts from tests of generated C. This experimental backend cannot carry the proof through C compilation.
