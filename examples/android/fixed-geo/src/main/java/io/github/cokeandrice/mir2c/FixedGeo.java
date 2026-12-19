package io.github.cokeandrice.mir2c;

/** A small, synchronous JNI binding for the generated fixed_geo kernel. */
public final class FixedGeo {
    static {
        System.loadLibrary("fixed_geo");
        System.loadLibrary("mir2c_jni");
    }

    private FixedGeo() {}

    /**
     * Return the zero-based index of the nearest point using squared Euclidean
     * distance. The first point wins a tie. Supply 1 to 32 points as interleaved
     * x,y pairs in the same integer units as the query. Do not mutate the array
     * during this call. Returns -1 for a null, odd, empty or oversized array, or
     * any coordinate outside [-180000000, 180000000].
     */
    public static native int nearestIndex(long x, long y, long[] xy);

    /** ABI of the loaded JNI library. This does not identify physical hardware. */
    public static native String abi();
}
