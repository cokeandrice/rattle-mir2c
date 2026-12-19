# Call a Rattle kernel from Android

This sample finds the closest point in a short list. The Kotlin app calls a Java API. A small JNI adapter validates the array, then calls the C11 generated from [fixed_geo](../fixed_geo/src/lib.rt). Both native libraries ship in one Android archive (AAR).

The library supports Android 7.0 (API 24) and later on `arm64-v8a` and `x86_64`. It needs no device permissions. It contains no Kotlin runtime or third-party runtime dependencies.

## Add the library to an existing app

Build the AAR below or download `fixed-geo-release.aar` and `SHA256SUMS` from the [Android preview](https://github.com/cokeandrice/rattle-mir2c/releases/tag/v0.2.0-preview.2). Check the digest, then copy the AAR into your app module's `libs` directory. Do not also include the raw `libfixed_geo.so` bundle. It would duplicate a native library.

Add this dependency in the app module's `build.gradle.kts` or `build.gradle`.

```kotlin
dependencies {
    implementation(files("libs/fixed-geo-release.aar"))
}
```

Use a minimum SDK of 24 or higher. If the app includes other native libraries, restrict its supported ABIs to the intersection of those libraries and this one. For a Java or Kotlin app that ships both supported ABIs, the Kotlin DSL setting is `android { defaultConfig { ndk { abiFilters += listOf("arm64-v8a", "x86_64") } } }`.

```kotlin
import io.github.cokeandrice.mir2c.FixedGeo

val points = longArrayOf(0, 0, 1000, 500, 2500, 2000, 4000, 3000)
val index = FixedGeo.nearestIndex(2400L, 1900L, points)
check(index == 2)
```

Pass 1 to 32 interleaved `x,y` pairs. The values are signed integers in the same units as the query, within ±180,000,000. The result is the zero-based index with the smallest squared Euclidean distance. The first point wins a tie. A null, empty, odd-length, oversized or out-of-range input returns `-1`. Keep the array unchanged for the duration of the call. This is planar math. It does not account for Earth curvature.

## Build and run the demo

Use JDK 17 or 21 and an Android SDK with Platform 36, Build Tools 36.0.0, NDK 27.2.12479018 and CMake 3.22.1. Set `ANDROID_HOME` or open this directory in Android Studio with the whole repository present. Gradle downloads its pinned distribution and dependencies on the first build. No Rattle installation is needed for this example.

Run these commands from the repository root. On Windows use `.\examples\android\gradlew.bat` in place of `examples/android/gradlew`.

```sh
examples/android/gradlew -p examples/android :fixed-geo:assembleRelease :demo:assembleDebug
```

- The reusable library is `examples/android/fixed-geo/build/outputs/aar/fixed-geo-release.aar`.
- The locally signed demo is `examples/android/demo/build/outputs/apk/debug/demo-debug.apk`.
- On Linux, inspect both ABIs with `bash scripts/check-android-aar.sh` using GNU readelf and unzip.

To test the AAR separately, build it first. Connect one authorized test device or start an emulator. The next command installs and runs instrumentation tests on connected devices. Use a test device without an existing copy of the demo. Gradle can remove the test packages afterwards.

```sh
examples/android/gradlew -p examples/android -PusePackagedAar :demo:connectedDebugAndroidTest
```

The flag excludes the library project. This forces the app to use the standalone AAR from the preceding build. Tests cover the eight on-screen cases, invalid inputs, the 32-point limit, 256 comparisons with Kotlin across every supported length, and the activity's rerun button.

## Confirm an ARM64 phone run

On a physical ARM64 phone with a 64-bit OS, install the demo APK and open **Rattle JNI demo**. Confirm **PASS 8 / 8** and **arm64-v8a · 64-bit process**. Tap **Run checks again**. Record the model, Android version, APK SHA-256 and result. The displayed ABI identifies the compiled library. It cannot establish that the hardware is physical.

CI uses an Android 15 x86_64 emulator. The ARM64 build and ELF checks leave physical ARM64 execution unverified.

## Adapt the binding

Start with [FixedGeo.java](fixed-geo/src/main/java/io/github/cokeandrice/mir2c/FixedGeo.java), [bridge.c](fixed-geo/src/main/jni/bridge.c) and [CMakeLists.txt](fixed-geo/CMakeLists.txt). For a new kernel, replace the generated files and update the JNI signature, keep rule, input checks and reference tests. The 32-point cap bounds stack use in this adapter. The generated kernel itself accepts longer valid slices.

The Rattle source proves the returned index is in bounds under its preconditions. Optimality and tie breaking are tested. The [proof boundary](../../docs/AUDIT.md) ends at MIR. This independent C11 path adds no native Android target to the Rattle compiler.
