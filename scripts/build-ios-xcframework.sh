#!/usr/bin/env bash
# Build an Apple iOS ARM64 + Simulator .xcframework from rattle-mir2c C11 output.
# Run on macOS with Xcode and both iOS SDKs installed.
# Usage:
#   ./build-ios-xcframework.sh <module_name> <source.c> <header_dir> [output_dir] [extra_header.h]
set -euo pipefail

if [ $# -lt 3 ] || [ $# -gt 5 ]; then
  echo "Usage: $0 <module_name> <source.c> <header_dir> [output_dir] [extra_header.h]" >&2
  exit 1
fi

MODULE="$1"
SRC="$2"
HDR_DIR="$3"
OUT_DIR="${4:-build/ios}"
MIN_IOS="15.0"

if [[ ! $MODULE =~ ^[a-zA-Z_][a-zA-Z0-9_]*$ || ! -f "$SRC" || ! -d "$HDR_DIR" ]]; then
  echo "Expected a C identifier, source file and public header directory" >&2
  exit 1
fi
mkdir -p "$OUT_DIR"
destination="$OUT_DIR/$MODULE.xcframework"
if [[ -e $destination ]]; then
  echo "Output already exists. Choose another output directory: $destination" >&2
  exit 1
fi
OUT_DIR=$(mktemp -d "$OUT_DIR/.xcbuild.XXXXXX")
trap 'rm -rf -- "$OUT_DIR"' EXIT
mkdir -p "$OUT_DIR"/{device,sim-arm64,sim-x86_64,sim,Headers}
headers=("$HDR_DIR"/*.h)
if [[ ! -f ${headers[0]} ]]; then
  echo "No public .h files found in $HDR_DIR" >&2
  exit 1
fi
cp "${headers[@]}" "$OUT_DIR/Headers/"
if [[ $# == 5 ]]; then
  if [[ ! -f $5 || $5 != *.h || -e "$OUT_DIR/Headers/${5##*/}" ]]; then
    echo "Supply a distinct extra public header" >&2
    exit 1
  fi
  cp "$5" "$OUT_DIR/Headers/"
fi
printf 'module %s {\n  umbrella "."\n  export *\n}\n' "$MODULE" > "$OUT_DIR/Headers/module.modulemap"

IOS_SDK="$(xcrun --sdk iphoneos --show-sdk-path)"
SIM_SDK="$(xcrun --sdk iphonesimulator --show-sdk-path)"

echo "==> Compiling iOS device (arm64)..."
xcrun clang -std=c11 -O2 -Wall -Wextra -Werror \
  -arch arm64 -isysroot "${IOS_SDK}" -mios-version-min="${MIN_IOS}" \
  -I "${HDR_DIR}" -c "${SRC}" -o "${OUT_DIR}/device/${MODULE}.o"
libtool -static -o "${OUT_DIR}/device/lib${MODULE}.a" "${OUT_DIR}/device/${MODULE}.o"

echo "==> Compiling iOS simulator (arm64 + x86_64)..."
xcrun clang -std=c11 -O2 -Wall -Wextra -Werror \
  -arch arm64 -isysroot "${SIM_SDK}" -mios-simulator-version-min="${MIN_IOS}" \
  -I "${HDR_DIR}" -c "${SRC}" -o "${OUT_DIR}/sim-arm64/${MODULE}.o"
xcrun clang -std=c11 -O2 -Wall -Wextra -Werror \
  -arch x86_64 -isysroot "${SIM_SDK}" -mios-simulator-version-min="${MIN_IOS}" \
  -I "${HDR_DIR}" -c "${SRC}" -o "${OUT_DIR}/sim-x86_64/${MODULE}.o"
libtool -static -o "${OUT_DIR}/sim-arm64/lib${MODULE}.a" "${OUT_DIR}/sim-arm64/${MODULE}.o"
libtool -static -o "${OUT_DIR}/sim-x86_64/lib${MODULE}.a" "${OUT_DIR}/sim-x86_64/${MODULE}.o"
lipo -create \
  "${OUT_DIR}/sim-arm64/lib${MODULE}.a" \
  "${OUT_DIR}/sim-x86_64/lib${MODULE}.a" \
  -output "${OUT_DIR}/sim/lib${MODULE}.a"

xcodebuild -create-xcframework \
  -library "${OUT_DIR}/device/lib${MODULE}.a" -headers "$OUT_DIR/Headers" \
  -library "${OUT_DIR}/sim/lib${MODULE}.a" -headers "$OUT_DIR/Headers" \
  -output "$destination"

echo "==> Built $destination"
