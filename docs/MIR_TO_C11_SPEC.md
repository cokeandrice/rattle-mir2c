# Rattle MIR to C11 lowering guide

The executable is an unproved Rattle program in [mir2c/src/main.rt](../mir2c/src/main.rt). Its [Bazel target](../mir2c/BUILD.bazel) links upstream compiler crates directly. The checked version of upstream is [3237c1496](https://github.com/anthropics/rattle/tree/3237c1496bb7566637d2bacf51c67d8c984d4e56). The example reports compiler build ID `178810e5606b0129`.

## Reproduce the example

Run `bash scripts/emit-fixed-geo.sh` at the repository root. To inspect the intermediate steps directly, use Bash on a bootstrapped x86-64 Linux host.

```bash
set -euo pipefail
bazel build //mir2c:mir2c //examples/fixed_geo:fixed_geo
tool=bazel-bin/mir2c/mir2c
geo=bazel-bin/examples/fixed_geo/fixed_geo
lib=bazel-bin/external/rattle+/library
mkdir -p build
out=$(mktemp -d build/inspect.XXXXXX)
"$tool" "$geo.rtb" --dump > "$out/mir.txt"
for ext in h c; do
    "$tool" "$geo.rtb" --symbols "$lib/core/core.rtb" \
        --symbols "$lib/alloc/alloc.rtb" --header fixed_geo.h \
        "--emit-$ext" > "$out/fixed_geo.$ext"
done
SANITIZE=1 bash scripts/test-c11.sh "$out"
```

The library's default Bazel build includes proof checks. Its code-only output group skips them. The `.rtb` archive alone carries no proof result, and the translator does not check the `.theorem` or `.typing` files.

## Decode an archive

1. Use `mir_library::without_directory(&bytes)` to locate and truncate the optional trailing export directory.
2. Use `file_header::Header::split`. Require kind `bodies`.
3. Use `file_header::split_versions` to advance past the version table.
4. Use `codegen::split_limits` to read the compilation limits. Compute the start offset as the length of the truncated buffer minus the remaining payload length.
5. Move that buffer into an `Arc` and use `encoding::from_shared_bytes` to decode `mir_library::Bodies`. The shared buffer backs lazy decoding.

`--dump` runs before C type resolution so it can show unsupported inputs. Both emission modes resolve declarations, check signatures and translate all selected bodies before writing output. A rejected lowering returns an error on stderr. Always check the exit code, since shell redirection can create an empty file.

## Resolve symbols and types

Use archives from one build. `--symbols` imports item names, checks the compiler ID and supplies no function bodies for linking. Exact names identify `core::slice::RefSlice`, `alloc::vec::Vec`, the global allocator and the supported methods. The ID fallback is limited to the example compiler when no dependency archives are supplied. A local method named `Vec2::new` is an ordinary call.

| MIR input | C representation or restriction |
| --- | --- |
| Unit, bool | `uint8_t` zero and `bool` |
| Signed and unsigned integers, 8 through 64 bits | Corresponding `intN_t` or `uintN_t` |
| Usize, isize | `size_t`, `ptrdiff_t`. The header requires 64-bit ranges |
| RawPointer, NonNull | `void *`. Shared slice data and its derived addresses retain `const` |
| Flat nonempty struct | One variant, scalar fields in order as `f0`, `f1`, etc. |
| Borrowed slice | `rt_Slice` with `const void *f0` and element count `size_t f1` |
| Vec with a global allocator | Typed pointer, length and capacity. Supports new, push and explicit C-side free for simple elements |

Terms refer to earlier entries. Allocator witnesses occupy indices but cannot stand in for a C type. Generic functions, 128-bit integers, floats, nested struct fields, empty structs, nested vectors, pointer vectors, tagged enums and custom allocators are rejected. Names are sanitized and collisions between emitted types and functions are errors.

## Lower bodies

- Parameters precede variables in the numbered locals. `WithStorage` creates a stack slot. `Assign`, `Load`, `Store` and `AddressOf` use typed C expressions. Unaligned projections fail.
- `Cond` and unsigned `Switch` become branches. `Block` and `Loop` push a scope, and `Exit(depth)` selects the block end or loop top by depth. Unsupported statements and calls to unprovided functions fail.
- Strict integer arithmetic assumes the original preconditions, including the absence of overflow. Signed unary negation lowers to `0 - (operand)`. Non-strict arithmetic modes, shifts, and absolute value are rejected. Bit counts convert through the operand's unsigned width, account for narrow leading zeros and handle zero explicitly.
- Passing `--freestanding` emits a `SIZE_MAX` guard accepting both 32-bit (`wasm32`) and 64-bit targets, omits `<stdlib.h>`, and rejects heap-allocated `Vec` operations.
- Some operations, including bit counts, byte swaps, traps and unreachable code, emit GCC/Clang builtins. The geometry example avoids them. See [the audit](AUDIT.md) before assuming another kernel is portable.
- Explicit layout queries (`SizeOf` and `AlignOf`) are rejected. For a load from a pointer slot the C caller must supply a live slot of type `void *`, not a pointer to an unrelated object.
- The emitter includes private new and push helpers only where called. Helpers check capacity doubling and byte count before `realloc`. Allocation failure aborts. The generated free function resets the owner. Copies of a live vector share the same allocation and must never be independently freed.

The ABI is a C data model for this translation. No binary compatibility with Rattle layouts or machine-code proof is implied.

## Link multiple kernels

Choose distinct header basenames and non-overlapping public C names. Generate each pair with the same emitter, compile each source separately and include both headers in the caller. A header guard preserves case and encodes underscores, hyphens and periods separately. Shared slice and vector declarations have independent versioned guards.

For scalar vectors such as `Vec<u8>`, include the generated header and call `rt_vec_uint8_t_free` from C. This function is now `static inline` and has no dynamic symbol. The caller and library must share the allocator. For an FFI boundary that needs a scalar-vector release symbol, expose a uniquely named C wrapper in the allocating library. Struct vector release symbols such as `rt_vec_fixed_geo_Point2D_free` stay external.
