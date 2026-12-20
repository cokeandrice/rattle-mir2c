#include "track_core.h"
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

int main(void) {
    /* 1. abs_diff_bounded */
    assert(track_core_abs_diff_bounded(10LL, 3LL) == 7ULL);
    assert(track_core_abs_diff_bounded(3LL, 10LL) == 7ULL);
    assert(track_core_abs_diff_bounded(-180000000LL, 180000000LL) == 360000000ULL);
    assert(track_core_abs_diff_bounded(180000000LL, -180000000LL) == 360000000ULL);

    /* 2. dist_sq_micro */
    track_core_MicroPoint p_origin = { 0LL, 0LL };
    assert(track_core_dist_sq_micro(p_origin, p_origin) == 0ULL);
    track_core_MicroPoint p_min = { -90000000LL, -180000000LL };
    track_core_MicroPoint p_max = { 90000000LL, 180000000LL };
    assert(track_core_dist_sq_micro(p_min, p_max) == 162000000000000000ULL);

    /* 3. nearest_point_index + is_off_track + slice_remaining_waypoints */
    track_core_MicroPoint track[4] = {
        { 10000000LL, 20000000LL },
        { 10008000LL, 20010000LL },
        { 10018000LL, 20020000LL },
        { 10026850LL, 20028100LL }
    };
    rt_Slice track_slice = { track, 4 };
    track_core_MicroPoint pos_mid = { 10017500LL, 20019500LL };
    assert(track_core_nearest_point_index(pos_mid, track_slice) == 2);
    assert(track_core_is_off_track(track[2], track_slice, 422500ULL) == false);
    track_core_MicroPoint pos_off = { 10019500LL, 20020000LL };
    assert(track_core_is_off_track(pos_off, track_slice, 422500ULL) == true);

    rt_Vec_track_core_MicroPoint tail2 = track_core_slice_remaining_waypoints(track_slice, 2);
    assert(tail2.len == 2 && tail2.ptr[0].f0 == track[2].f0 && tail2.ptr[1].f0 == track[3].f0);
    rt_vec_track_core_MicroPoint_free(&tail2);

    /* 4. clamp_i64, wrap_heading_cdeg, smooth_heading_cdeg */
    assert(track_core_clamp_i64(-50, 0, 100) == 0);
    assert(track_core_clamp_i64(250, 0, 100) == 100);
    assert(track_core_clamp_i64(42, 0, 100) == 42);
    assert(track_core_wrap_heading_cdeg(-72000) == 0);
    assert(track_core_wrap_heading_cdeg(-100) == 35900);
    assert(track_core_wrap_heading_cdeg(36000) == 0);
    assert(track_core_wrap_heading_cdeg(108000) == 0);
    /* Crossing north 355 -> 5 deg smoothly moves forward, not backwards */
    int64_t h_north = track_core_smooth_heading_cdeg(35500, 500, 500);
    assert(h_north == 0);
    int64_t h_rev = track_core_smooth_heading_cdeg(500, 35500, 500);
    assert(h_rev == 0);

    /* 5. kalman_step jitter damping & Earth bounds */
    track_core_FilterState s0 = { 10000000LL, 20000000LL, 0LL, 0LL, 4500LL, false, 0 };
    track_core_FilterState s_jitter = track_core_kalman_step(s0, 10000100LL, 20000100LL, 1000LL, 350LL, 120LL);
    assert(s_jitter.f0 == 10000035LL && s_jitter.f1 == 20000035LL);
    assert(s_jitter.f2 == 12LL && s_jitter.f3 == 12LL);
    /* Extreme bounds safety */
    track_core_FilterState s_ext = { 90000000LL, 180000000LL, 10000LL, 10000LL, 35999LL, false, 0 };
    track_core_FilterState s_ext2 = track_core_kalman_step(s_ext, -90000000LL, -180000000LL, 5000LL, 1000LL, 500LL);
    assert(s_ext2.f0 >= -90000000LL && s_ext2.f0 <= 90000000LL);
    assert(s_ext2.f1 >= -180000000LL && s_ext2.f1 <= 180000000LL);
    assert(s_ext2.f2 >= -10000LL && s_ext2.f2 <= 10000LL);

    /* 6. project_on_segment_micro & project_on_track_micro (mid-segment & global huge distance) */
    track_core_MicroPoint seg_a = { 10000000LL, 20000000LL };
    track_core_MicroPoint seg_b = { 10000000LL, 20010000LL }; /* straight east line */
    track_core_MicroPoint north_of_mid = { 10000200LL, 20005000LL };
    track_core_SegmentProjection pr = track_core_project_on_segment_micro(north_of_mid, seg_a, seg_b, 3);
    assert(pr.f0 == 10000000LL && pr.f1 == 20005000LL && pr.f2 == 40000ULL && pr.f3 == 3);
    /* Huge antipodal segment overflow safety */
    track_core_SegmentProjection pr_big = track_core_project_on_segment_micro(p_origin, p_min, p_max, 0);
    assert(pr_big.f0 >= -90000000LL && pr_big.f0 <= 90000000LL && pr_big.f1 >= -180000000LL && pr_big.f1 <= 180000000LL);

    track_core_MicroPoint east_track[2] = { seg_a, seg_b };
    rt_Slice east_slice = { east_track, 2 };
    track_core_SegmentProjection prt = track_core_project_on_track_micro(north_of_mid, east_slice);
    assert(prt.f0 == 10000000LL && prt.f1 == 20005000LL && prt.f3 == 0);

    /* 7. track_step hysteresis snap-in (<=250 udeg ~25m), hold (320 udeg ~32m), unlock (>420 udeg ~42m) */
    uint64_t snap_in = 250ULL * 250ULL;   /* 62500 */
    uint64_t snap_out = 420ULL * 420ULL;  /* 176400 */
    /* Start unsnapped 20m north of line -> alpha=1000 snaps immediately */
    track_core_FilterState st0 = { 10000000LL, 20005000LL, 0LL, 0LL, 9000LL, false, 0 };
    track_core_FilterState st1 = track_core_track_step(
        st0, 10000200LL, 20005000LL, 9000LL, 600LL, 1000LL, 1000LL, 0LL,
        east_slice, snap_in, snap_out, 135LL, 9000LL
    );
    assert(st1.f5 == true && st1.f0 == 10000000LL);

    /* At 32m north while snapped -> stays snapped (hysteresis hold!) */
    track_core_FilterState st2 = track_core_track_step(
        st1, 10000320LL, 20005000LL, 9000LL, 600LL, 1000LL, 1000LL, 0LL,
        east_slice, snap_in, snap_out, 135LL, 9000LL
    );
    assert(st2.f5 == true && st2.f0 == 10000000LL);

    /* At 48m north while snapped -> releases cleanly */
    track_core_FilterState st3 = track_core_track_step(
        st2, 10000480LL, 20005000LL, 9000LL, 600LL, 1000LL, 1000LL, 0LL,
        east_slice, snap_in, snap_out, 135LL, 9000LL
    );
    assert(st3.f5 == false && st3.f0 == 10000480LL);

    /* 8. Low-speed heading lock (< 135 cm/s = ~3 mph keeps heading frozen even on 180 deg raw jump) */
    track_core_FilterState st_stop = track_core_track_step(
        st1, 10000050LL, 20005000LL, 27000LL, 40LL, 1000LL, 1000LL, 0LL,
        east_slice, snap_in, snap_out, 135LL, 9000LL
    );
    assert(st_stop.f4 == 9000LL);

    printf("track_kalman C11 tests passed\n");
    return 0;
}