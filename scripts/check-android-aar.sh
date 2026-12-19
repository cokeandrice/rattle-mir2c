#!/usr/bin/env bash
# Check the release archive with GNU readelf and Info-ZIP, without executing it.
set -euo pipefail
export LC_ALL=C

aar=${1:-examples/android/fixed-geo/build/outputs/aar/fixed-geo-release.aar}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

unzip -p "$aar" classes.jar > "$tmp/classes.jar"
unzip -Z1 "$tmp/classes.jar" | grep -x 'io/github/cokeandrice/mir2c/FixedGeo.class'
unzip -p "$aar" proguard.txt | grep -F -- '-keep class io.github.cokeandrice.mir2c.FixedGeo'

for abi in arm64-v8a x86_64; do
    case "$abi" in
        arm64-v8a) machine='AArch64' ;;
        x86_64) machine='Advanced Micro Devices X86-64' ;;
    esac
    for name in fixed_geo mir2c_jni; do
        so="lib$name.so"
        file="$tmp/$so"
        unzip -p "$aar" "jni/$abi/$so" > "$file"
        readelf -hW "$file" | grep -F "$machine"
        readelf -dW "$file" | grep -F '(SONAME)' | grep -F "[$so]"
        readelf -lW "$file" > "$tmp/segments"
        count=0
        while read -r kind rest; do
            [[ $kind == LOAD ]] || continue
            align=${rest##* }
            if ((align < 16384)); then
                echo "$abi/$so has LOAD alignment below 16 KiB" >&2
                exit 1
            fi
            ((++count))
        done < "$tmp/segments"
        ((count > 0))
    done
    readelf -dW "$tmp/libmir2c_jni.so" | grep -F '(NEEDED)' | grep -F '[libfixed_geo.so]'
    readelf --dyn-syms -W "$tmp/libfixed_geo.so" | grep -E 'GLOBAL +DEFAULT +[0-9]+ +fixed_geo_nearest_index$'
    readelf --dyn-syms -W "$tmp/libmir2c_jni.so" > "$tmp/jni"
    grep -E 'UND +fixed_geo_nearest_index$' "$tmp/jni"
    for method in nearestIndex abi; do
        grep -E "GLOBAL +DEFAULT +[0-9]+ +Java_io_github_cokeandrice_mir2c_FixedGeo_$method$" "$tmp/jni"
    done
    echo "Verified $abi JNI linkage and ELF alignment"
done
