# Working on rattle-mir2c

Run commands at the repository root. Start with the cheapest check that exercises your change.

| Change | Check |
| --- | --- |
| Checked-in geometry C or C boundary | `SANITIZE=1 bash scripts/test-c11.sh` |
| Rust mirror | `cargo test --offline --manifest-path examples/fixed_geo/Cargo.toml` |
| Transpiler or AnTT example | `bash scripts/emit-fixed-geo.sh` and `bash scripts/test-mir.sh` |
| One-command CLI | `bash scripts/test-cli.sh` after building fixtures with `bash scripts/test-mir.sh` |
| Shell packaging | `shellcheck scripts/*.sh` plus the target build in README.md |
| Android binding or demo | Build both modules as in [the Android guide](examples/android/README.md). Run `bash scripts/check-android-aar.sh` on Linux and the packaged AAR tests on a test device or emulator |

The first two paths need no Rattle compiler. For the last two Linux Rattle scripts, check for `../rattle/rattle/build/rattle` first. If the compiler already exists elsewhere, set the path in `MODULE.bazel` to the directory containing its `MODULE.bazel`. Avoid repeating the multi-hour bootstrap. See [README.md](README.md) for a fresh installation.

For the combined Linux regression suite, run `bash scripts/test-translator.sh`. Add `--proof` for the full geometry proof and comparison against that build. Trusted `.rt` files that only need core and std can be translated directly with the prebuilt development kit using `./mir2c translate my_kernel.rt --out generated`. The kit's direct source translation does not check proofs.

## Investigating an archive

- Use `bazel-bin/mir2c/mir2c bazel-bin/examples/fixed_geo/fixed_geo.rtb --dump`. Keep dumps and trial emissions under `build/`.
- Use Rattle's decoder. Strip the directory, split header, versions and limits, then decode shared `Bodies` at the resulting offset. [The lowering guide](docs/MIR_TO_C11_SPEC.md) has exact APIs and paths.
- Compare the dump's compiler ID across archives. It is distinct from the Git revision. Supply `core.rtb` and `alloc.rtb` from that build. Avoid matching user-defined symbols by substring.
- When changing an operation, add a small real archive fixture in `tests/mir`. Test both emit modes. Rejected inputs should exit nonzero with empty stdout. Check mode, width, promotions, zero and boundary inputs.
- Change the emitter in `mir2c/src/main.rt`. Review freshly emitted files together before replacing `examples/fixed_geo/generated/fixed_geo.{c,h}`. Keep manual input validation in `examples/fixed_geo/fixed_geo_checked.h`.

## AnTT

- Use the built-in product `×`. Importing `◌×◌` from the generated prelude fails.
- In loop proofs use `now.args.skip` for the original argument, `now.i` for the current local and `now.points.now` for the current slice model.
- Consume linear values or provide a suitable `Drop` implementation. The example derives `Drop` for its flat point type.
- A successful C test, Rust test, `--output_groups=code` build or MIR dump establishes no proof. Report what actually ran. Keep [the audit notes](docs/AUDIT.md) current.
