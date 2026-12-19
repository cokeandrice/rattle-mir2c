#!/usr/bin/env bash
# Package a previously built CLI, trusted archives, C checks and upstream notices.
set -euo pipefail
cd "$(dirname "$0")/.."
dev=0
if [[ ${1:-} == --dev ]]; then
    dev=1
    shift
fi
upstream=${1:-../rattle}
tool=${2:-bazel-bin/mir2c/mir2c}
bin=${3:-bazel-bin}
geo=$bin/examples/fixed_geo/fixed_geo
lib=$bin/external/rattle+/library
revision=$(git -C "$upstream" rev-parse HEAD)
if [[ $revision != 3237c1496bb7566637d2bacf51c67d8c984d4e56 ]] ||
    ! git -C "$upstream" diff --quiet HEAD --; then
    echo "Use a clean pinned Rattle checkout for dependency archives and notices." >&2
    exit 1
fi
if [[ ! -x $tool || ! -s $geo.theorem || ! -s $geo.typing ]]; then
    echo "Build mir2c and the proved fixed_geo target before packaging." >&2
    exit 1
fi
mkdir -p build
stage=$(mktemp -d build/package.XXXXXX)
name=rattle-mir2c-linux-x86_64
if (( dev )); then
    name=rattle-mir2c-dev-linux-x86_64
fi
dir=$stage/$name
mkdir -p "$dir"/{scripts,upstream,libexec}
cp "$tool" "$dir/libexec/mir2c"
cp scripts/mir2c "$dir/mir2c"
chmod +x "$dir/mir2c"
cp "$geo.rtb" "$lib/core/core.rtb" "$lib/alloc/alloc.rtb" "$dir/"
cp LICENSE "$dir/"
cp scripts/{run-demo,test-c11}.sh "$dir/scripts/"
cp --parents skills/rattle-mir2c/SKILL.md "$dir/"
# Never sweep local backups, compiled files or extra sources into a public archive.
cp --parents examples/fixed_geo/{generated/fixed_geo.c,generated/fixed_geo.h,fixed_geo_checked.h} \
    examples/fixed_geo/{tests/test_c11.c,tests/test_vec_limits.c,src/lib.rt,src/dialect.rs} \
    examples/fixed_geo/{specs/Lib.antt,proofs/Invariants.antt,proofs/Lib.antt} "$dir/"
# Include licenses for the statically linked compiler, AnTT, musl and the
# standard library. One tracked license is a symlink to a sibling license.
git -C "$upstream" ls-files -z |
    grep -zE '(^|/)(LICENSE|LICENCE|NOTICE|COPYING|COPYRIGHT|PATENTS|UNLICENSE)([.-][^/]*)?$' |
    tar -C "$upstream" --dereference --hard-dereference -cf - --null -T - | tar -C "$dir/upstream" -xf -
cat > "$dir/README.md" <<'EOF'
# Rattle MIR to C11 demo

On x86-64 Linux with AVX2, Bash, Python 3.9+ and a C compiler, run `bash scripts/run-demo.sh`.
The script dumps fixed_geo.rtb, generates a header and source, checks both
against the reference output, then builds and runs the tests. To enable GCC
or Clang sanitizers, use `SANITIZE=1 bash scripts/run-demo.sh`.
Coding agents can use `skills/rattle-mir2c/SKILL.md` in this bundle.

For another compatible, trusted archive, run
`./mir2c check my_kernel.rtb --json` and
`./mir2c translate my_kernel.rtb --out generated` from this directory.
Choose a new output directory. Pass both `--symbols path/to/core.rtb` and
`--symbols path/to/alloc.rtb` if replacing the supplied dependencies.
Creating new archives from source requires a Rattle compiler.

Only process trusted archives.
The CLI does not verify proofs. The C translation is unproved. See the source
contracts and fixed_geo_checked.h before calling the raw C functions.
Upstream license and notice files are in the upstream directory.
EOF
printf '\nRattle revision %s\n' "$revision" >> "$dir/README.md"
if (( dev )); then
    cp "$upstream/rattle/build/rattle" "$dir/libexec/rattle"
    for dep in core std; do
        cp "$lib/$dep/$dep".rt{c,i} "$dir/libexec/"
    done
    cp scripts/toolchain.sha256 "$dir/toolchain.sha256"
    cp tests/mir/bytes.rt "$dir/bytes.rt"
    cat >> "$dir/README.md" <<'EOF'

## Offline development kit

Check the download against the release SHA256SUMS before extraction. Inside
the kit, run `sha256sum --check SHA256SUMS` before using its executables.
Run `./mir2c translate bytes.rt --out generated` to compile the small example.
Edit a copy or supply a trusted .rt file with core and std dependencies.
The output includes the new .rtb, .h and .c. Use --name for the crate name.
This uses the unproved Rattle bodies step. It does not run AnTT or establish
that a source contract holds. Use the repository's Bazel build for proofs.
The compiler binary is from the upstream revision above. See upstream/
for its notices and licenses. The toolchain manifest pins the compiler and
interfaces separately from the project binaries.
EOF
    (
        cd "$dir"
        sha256sum --check toolchain.sha256
        ./mir2c translate bytes.rt --out build/bytes
        ./mir2c translate examples/fixed_geo/src/lib.rt --name fixed_geo --out build/geo
        cmp fixed_geo.rtb build/geo/fixed_geo.rtb
    )
fi
(
    cd "$dir"
    bash scripts/run-demo.sh
    find . -type f ! -path './build/*' ! -path './SHA256SUMS' -print0 |
        LC_ALL=C sort -z | xargs -0 sha256sum > SHA256SUMS
)
# Normalize permissions and tar metadata, including the builder's user and group.
find "$dir" -type f -exec chmod 0644 {} +
chmod 0755 "$dir/mir2c" "$dir/libexec/mir2c" "$dir"/scripts/*.sh
if (( dev )); then chmod 0755 "$dir/libexec/rattle"; fi
tar -C "$stage" --exclude="$name/build" --sort=name --mtime=@0 \
    --numeric-owner --owner=0 --group=0 --mode='u=rwX,go=rX' -cf - "$name" |
    gzip -n > "$stage/$name.tar.gz"
echo "Tested demo bundle"
sha256sum "$stage/$name.tar.gz"
