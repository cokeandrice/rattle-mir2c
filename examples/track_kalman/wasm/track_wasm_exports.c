/* Freestanding WebAssembly export wrapper for track_core (zero heap allocation). */
#include "track_core.h"

#define MAX_TRACK_PTS 1024

static track_core_MicroPoint g_track_buf[MAX_TRACK_PTS];
static int64_t g_out_buf[7];

#if defined(__wasm__)
#define WASM_EXPORT __attribute__((visibility("default")))
#else
#define WASM_EXPORT
#endif

WASM_EXPORT
track_core_MicroPoint *wasm_get_track_buf(void) {
    return g_track_buf;
}

WASM_EXPORT
int64_t *wasm_get_out_buf(void) {
    return g_out_buf;
}

WASM_EXPORT
int32_t wasm_get_max_track_pts(void) {
    return MAX_TRACK_PTS;
}

WASM_EXPORT
void wasm_kalman_step(
    int64_t s_lat,
    int64_t s_lng,
    int64_t s_vlat,
    int64_t s_vlng,
    int64_t s_hdg,
    int32_t s_snapped,
    int32_t s_idx,
    int64_t raw_lat,
    int64_t raw_lng,
    int64_t dt_ms,
    int64_t alpha_milli,
    int64_t beta_milli
) {
    track_core_FilterState prev = {
        s_lat, s_lng, s_vlat, s_vlng, s_hdg, s_snapped != 0, (size_t)(s_idx < 0 ? 0 : s_idx)
    };
    track_core_FilterState next = track_core_kalman_step(
        prev, raw_lat, raw_lng, dt_ms, alpha_milli, beta_milli
    );
    g_out_buf[0] = next.f0;
    g_out_buf[1] = next.f1;
    g_out_buf[2] = next.f2;
    g_out_buf[3] = next.f3;
    g_out_buf[4] = next.f4;
    g_out_buf[5] = next.f5 ? 1LL : 0LL;
    g_out_buf[6] = (int64_t)next.f6;
}

WASM_EXPORT
void wasm_track_step(
    int64_t s_lat,
    int64_t s_lng,
    int64_t s_vlat,
    int64_t s_vlng,
    int64_t s_hdg,
    int32_t s_snapped,
    int32_t s_idx,
    int64_t raw_lat,
    int64_t raw_lng,
    int64_t raw_hdg_cdeg,
    int64_t speed_cmps,
    int64_t dt_ms,
    int64_t alpha_milli,
    int64_t beta_milli,
    int32_t track_len,
    uint64_t snap_in_sq,
    uint64_t snap_out_sq,
    int64_t min_hdg_cmps,
    int64_t seg_hdg_cdeg
) {
    size_t len = (size_t)(track_len <= 0 ? 0 : (track_len > MAX_TRACK_PTS ? MAX_TRACK_PTS : track_len));
    if (len == 0) {
        wasm_kalman_step(
            s_lat, s_lng, s_vlat, s_vlng, s_hdg, s_snapped, s_idx,
            raw_lat, raw_lng, dt_ms, alpha_milli, beta_milli
        );
        return;
    }
    track_core_FilterState prev = {
        s_lat, s_lng, s_vlat, s_vlng, s_hdg, s_snapped != 0, (size_t)(s_idx < 0 ? 0 : s_idx)
    };
    rt_Slice slice = { g_track_buf, len };
    track_core_FilterState next = track_core_track_step(
        prev, raw_lat, raw_lng, raw_hdg_cdeg, speed_cmps, dt_ms,
        alpha_milli, beta_milli, slice, snap_in_sq, snap_out_sq,
        min_hdg_cmps, seg_hdg_cdeg
    );
    g_out_buf[0] = next.f0;
    g_out_buf[1] = next.f1;
    g_out_buf[2] = next.f2;
    g_out_buf[3] = next.f3;
    g_out_buf[4] = next.f4;
    g_out_buf[5] = next.f5 ? 1LL : 0LL;
    g_out_buf[6] = (int64_t)next.f6;
}
