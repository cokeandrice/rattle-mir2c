# Audit and verification boundaries

This project has one proof-backed example and an experimental C emitter. The [Rattle contracts](../examples/fixed_geo/src/lib.rt) describe what AnTT checks. The translator runs outside that proof and cannot determine from an archive whether its producer checked the contracts.

## Findings and regression checks

| Finding | Behavior to preserve | How to check |
| --- | --- | --- |
| Float bit patterns printed as integers | Reject float types and constants, including those inside function bodies | `tests/mir/floats.rt` |
| Arithmetic mode dropped | Match strict integer cases explicitly. Reject wrapping, saturating, float modes, shifts, abs and negation | `tests/mir/shifts.rt` exercises an operator. `wrapping.rt` calls a core method |
| Layout and pointer qualification | Reject explicit MIR layout queries. Qualify a read-only pointer slot as `void * const *` | `tests/mir/layout.rt` and `counts_read_slot` |
| Bit counts used the wrong width | Narrow signed values to unsigned at the same width before widening. Handle zero explicitly | `tests/mir/counts.c` |
| User constructors matched Vec helpers | Match exact dependency names. Reject ordinary external calls | `Vec2::new` in `tests/mir/counts.rt` |
| Missing type information produced guessed C | Reject unknown terms, unresolved fields, empty or multi-variant types, generic functions and unsupported Vec arguments | `tests/mir/tagged.rt` and inspection of `collect_term_tys` |
| Sanitized identifiers collided | Reserve emitted names, reject collisions and prefix header guards | `tests/mir/collision.rt` and `2counts.h` |
| Two generated kernels hid each other or defined shared types and functions twice | Escape header basenames, guard runtime types separately and inline scalar vector cleanup in the header | `tests/mir/together.c` links `counts` and `bytes` with both header orders and repeated includes |
| Failed translations could leave shell redirect targets empty | The high-level CLI stages both files in a temporary directory before renaming the pair. Check mode discards its outputs | `scripts/test-cli.sh` compares native output, exercises two kernels and checks failures with a missing dependency, invalid name, rejected MIR and existing output |
| Unaligned places lowered as ordinary dereferences | Fail in `emit_place_addr` for loads, stores and address calculations | Code inspection. A direct fixture remains desirable |
| Slice reads discarded const | Propagate read-only pointers through local copies and address calculations | Compile with `-Wcast-qual -Werror` |
| Vector growth wrapped before realloc | Check both doubling and allocation size before requesting memory | `test_vec_limits.c` intercepts abort and allocation. `test_c11.c` covers repeated growth and cleanup |
| Erased contracts left C callers exposed | Provide optional value-checking query wrappers. Keep pointer ownership with the caller | Invalid paths, invalid coordinates and unchanged outputs in `test_c11.c` |
| Platform claims exceeded evidence | Require 64-bit size and difference types. Build two Android ABIs and inspect every LOAD segment. Stage headers separately for iOS | Platform jobs in `.github/workflows/ci.yml` |

## Remaining risks

- **Proof transfer.** No proof connects the handwritten emitter, allocation helpers, C semantics, optimizer or foreign ABI to MIR. A successful build is only evidence for the tested path. Use trusted local archives, dependencies and caches.
- **Archive compatibility.** Matching compiler IDs are necessary but insufficient. The reader skips version tables, and does not validate every reference, arity, layout or cross-archive collision. The name table keeps the first item for an ID.
- **Data layout.** The translator does not model custom alignment, niches, padding, object provenance, full aliasing rules or general drop semantics. Restrict use to ordinary flat value types. Manually check pointer lifetimes, alignment, slice lengths and ownership. Do not transfer C structs as raw Rattle memory.
- **Arithmetic.** Strict operations assume their MIR preconditions. Invalid inputs can still trigger undefined behavior, including signed overflow or division by zero. Casts into signed integers outside their range depend on the C implementation. Review all operations for a new kernel.
- **Combining kernels.** Generate all kernels with the same emitter. Choose distinct header basenames and disjoint C identifiers after sanitization. The emitter cannot detect public name collisions between independent archives. Scalar vector cleanup is now header-only and requires the caller and library to use the same allocator. Struct vector cleanup remains exported.
- **Coverage.** Operations using compiler builtins require a compatible compiler. The sample's proof leaves geometric optimality and tie breaking to tests. No runtime test on a phone or embedded target is implied by a cross-build.

## Prebuilt development kit

The kit pins the compiler and standard library inputs in [toolchain.sha256](../scripts/toolchain.sha256). The compiler from Rattle revision `3237c1496bb7566637d2bacf51c67d8c984d4e56` matched both final bootstrap stages byte for byte. The offline compiler produced the same `.rtb` bytes as Bazel for `fixed_geo`, `counts` and `bytes`. The two test fixtures are deliberately unproved. Matching hashes are a reproducibility check. They give no proof of compiler correctness or translation correctness. Only run trusted tools and source files.

The [regression script](../scripts/test-translator.sh) rebuilds the translator and checks source translation, rejection behavior, generated file equality, C sanitizer tests and the exported geometry vector release symbol. Only the `--proof` path also requests the AnTT target. The build explicitly selects the default output group so a code-only Bazel configuration cannot leave old proof artifacts standing in for current checks.

The hosted translator job pins the release archive by SHA-256 before extracting it and checks the individual toolchain files against this checkout. The kit supplies the compiler. The job builds its own translator with Bazel and regenerates C from the checked-out source. Push and pull request runs omit the proof step. The workflow dispatch form can request it explicitly.

## Android JNI example

The [adapter](../examples/android/fixed-geo/src/main/jni/bridge.c) rejects null, empty, odd-length and oversized arrays before copying up to 64 Java longs. It checks for a pending JNI exception and passes the copied coordinates through the checked C wrapper. The 32-point limit bounds stack use and makes the result representable as a Java int.

The [AAR check](../scripts/check-android-aar.sh) inspects the Java class, keep rule, both ELF architectures, 16 KiB segment alignment, SONAMEs, native dependency and entry points. CI runs the demo against the packaged AAR on Android 15 x86_64, compares the four packaged native files and checks four instrumentation tests. The ARM64 path still needs a physical run. These checks do not transfer AnTT proofs through C, JNI, the JVM or Android.

For a new operation, compare a minimal archive dump with upstream MIR definitions. Add a fixture for each accepted width and mode, an unsupported case that leaves stdout empty, and a C test against an independent reference. Run [the source and regeneration checks](../AGENTS.md) before widening the documented subset.
