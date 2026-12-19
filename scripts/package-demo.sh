#!/usr/bin/env bash
# Package a previously built CLI, trusted archives, C checks and upstream notices.
set -euo pipefail
cd "$(dirname "$0")/.."
upstream=${1:-../rattle}
tool=${2:-bazel-bin/mir2c/mir2c}
bin=${3:-bazel-bin}
geo=$bin/examples/fixed_geo/fixed_geo
lib=$bin/external/rattle+/library
revision=$(git -C "$upstream" rev-parse HEAD)
if [[ ! -x $tool || ! -s $geo.theorem || ! -s $geo.typing ]]; then
    echo "Build mir2c and the proved fixed_geo target before packaging." >&2
    exit 1
fi
mkdir -p build
stage=$(mktemp -d build/package.XXXXXX)
name=rattle-mir2c-linux-x86_64
dir=$stage/$name
mkdir -p "$dir"/{scripts,examples/fixed_geo,upstream}
cp "$tool" "$dir/mir2c"
cp "$geo.rtb" "$lib/core/core.rtb" "$lib/alloc/alloc.rtb" "$dir/"
cp LICENSE "$dir/"
cp scripts/{run-demo,test-c11}.sh "$dir/scripts/"
cp -R examples/fixed_geo/{generated,tests,fixed_geo_checked.h,src,specs,proofs} "$dir/examples/fixed_geo/"
git -C "$upstream" ls-files -z -- LICENSE NOTICE rattle |
    grep -zE '(^|/)(LICENSE|LICENCE|NOTICE|COPYING|COPYRIGHT|UNLICENSE)([.-][^/]*)?$' |
    tar -C "$upstream" -cf - --null -T - | tar -C "$dir/upstream" -xf -
cat > "$dir/README.md" <<'EOF'
# Rattle MIR to C11 demo

On x86-64 Linux with AVX2, Bash and a C compiler, run `bash scripts/run-demo.sh`.
The script dumps fixed_geo.rtb, generates a header and source, checks both
against the reference output, then builds and runs the tests. To enable GCC
or Clang sanitizers, use `SANITIZE=1 bash scripts/run-demo.sh`.

Only process trusted archives.
The CLI does not verify proofs. The C translation is unproved. See the source
contracts and fixed_geo_checked.h before calling the raw C functions.
Upstream license and notice files are in the upstream directory.
EOF
printf '\nRattle revision %s\n' "$revision" >> "$dir/README.md"
(
    cd "$dir"
    bash scripts/run-demo.sh
    sha256sum mir2c ./*.rtb examples/fixed_geo/generated/fixed_geo.{c,h} > SHA256SUMS
)
tar -C "$stage" --exclude="$name/build" -czf "$stage/$name.tar.gz" "$name"
echo "Tested demo bundle"
sha256sum "$stage/$name.tar.gz"
