#!/usr/bin/env bash
# One-time Linux bootstrap. Reuse the finished compiler on subsequent runs.
set -euo pipefail
project=$(cd "$(dirname "$0")/.." && pwd)
prebuilt=

revision=3237c1496bb7566637d2bacf51c67d8c984d4e56
workdir="${HOME}/rattle-lab"
poweroff=0
while (( $# )); do
    case $1 in
        --prebuilt) prebuilt=$(realpath "${2:?missing development kit directory}"); shift 2 ;;
        --workdir) workdir=${2:?missing directory}; shift 2 ;;
        --poweroff) poweroff=1; shift ;;
        *) echo "Usage: $0 [--workdir DIR] [--prebuilt KIT_DIR] [--poweroff]" >&2; exit 2 ;;
    esac
done
mkdir -p "$workdir"
cd "$workdir"
workdir=$PWD
exec > >(tee -a "$workdir/bootstrap.log") 2>&1
status="$workdir/bootstrap.status"
echo "RUNNING $(date -u)" > "$status"
record_status() {
    local rc=$?
    if (( rc )); then
        echo "FAILED $rc $(date -u)" > "$status"
    fi
}
trap record_status EXIT

if [[ $(uname -sm) != "Linux x86_64" ]] || ! grep -qw avx2 /proc/cpuinfo; then
    echo "Rattle requires x86-64 Linux with AVX2." >&2
    exit 1
fi
for tool in git bazel gcc; do
    command -v "$tool" >/dev/null || { echo "Missing $tool. See README.md." >&2; exit 1; }
done
if [[ ! -e rattle ]]; then
    git init -q rattle
    git -C rattle remote add origin https://github.com/anthropics/rattle.git
    git -C rattle fetch --depth=1 origin "$revision"
    git -C rattle checkout --detach "$revision"
fi
if [[ $(git -C rattle rev-parse HEAD) != "$revision" ]] ||
    ! git -C rattle diff --quiet HEAD --; then
    echo "Expected clean Rattle sources at $revision. Choose a fresh --workdir." >&2
    exit 1
fi

cd rattle/rattle
bazel --version
if [[ -n $prebuilt ]]; then
    (cd "$prebuilt" && sha256sum --check "$project/scripts/toolchain.sha256")
    if [[ -e build/rattle || -L build/rattle ]]; then
        if [[ ! -x build/rattle ]] || ! cmp -s "$prebuilt/libexec/rattle" build/rattle; then
            echo "Existing compiler differs from the pinned prebuilt. Use a fresh --workdir." >&2
            exit 1
        fi
        echo "Reusing matching compiler $PWD/build/rattle"
    else
        mkdir -p build
        install -m 755 "$prebuilt/libexec/rattle" build/rattle
        echo "Installed the pinned compiler from the development kit"
    fi
elif [[ -x build/rattle ]]; then
    echo "Reusing existing compiler $PWD/build/rattle"
else
    for tool in rustup cargo; do
        command -v "$tool" >/dev/null || { echo "Missing $tool. See README.md." >&2; exit 1; }
    done
    (cd ../antt && rustup target add x86_64-unknown-linux-musl)
    ./bootstrap.sh
    test -x build/rattle
fi
echo "BOOTSTRAP_SUCCESS $(date -u)" > "$status"
echo "Compiler available at $PWD/build/rattle"
if (( poweroff )); then
    echo "Powering off in 60 seconds as requested."
    sleep 60
    sudo poweroff
fi
