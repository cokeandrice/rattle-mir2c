#include <jni.h>
#include "fixed_geo_checked.h"

enum { MAX_POINTS = 32 };

JNIEXPORT jint JNICALL Java_io_github_cokeandrice_mir2c_FixedGeo_nearestIndex(
        JNIEnv *env, jclass receiver, jlong x, jlong y, jlongArray xy) {
    (void) receiver;
    if (xy == NULL) return -1;
    jsize count = (*env)->GetArrayLength(env, xy);
    if (count <= 0 || count > 2 * MAX_POINTS || count % 2) return -1;
    jlong data[2 * MAX_POINTS];
    (*env)->GetLongArrayRegion(env, xy, 0, count, data);
    if ((*env)->ExceptionCheck(env)) return -1;
    fixed_geo_Point2D points[MAX_POINTS];
    for (jsize i = 0; i < count / 2; ++i) {
        points[i].f0 = data[2 * i];
        points[i].f1 = data[2 * i + 1];
    }
    const fixed_geo_Point2D query = { x, y };
    size_t result;
    if (!fixed_geo_try_nearest_index(query, points, (size_t)count / 2, &result)) return -1;
    return (jint)result;
}

JNIEXPORT jstring JNICALL Java_io_github_cokeandrice_mir2c_FixedGeo_abi(
        JNIEnv *env, jclass receiver) {
    (void) receiver;
#if defined(__aarch64__)
    return (*env)->NewStringUTF(env, "arm64-v8a");
#elif defined(__x86_64__)
    return (*env)->NewStringUTF(env, "x86_64");
#else
#error Unsupported Android ABI
#endif
}
