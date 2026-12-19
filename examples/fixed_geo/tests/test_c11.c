#include "../fixed_geo_checked.h"
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>

static void test_suffix_growth(void) {
    fixed_geo_Point2D points[65];
    for (size_t i = 0; i < 65; ++i) {
        points[i] = (fixed_geo_Point2D){ (int64_t)i, -(int64_t)i };
    }
    const rt_Slice slice = { points, 65 };
    for (size_t skip = 0; skip <= 66; ++skip) {
        rt_Vec_fixed_geo_Point2D result = fixed_geo_slice_suffix(slice, skip);
        assert(result.len == (skip < 65 ? 65 - skip : 0));
        assert(result.len <= result.cap);
        for (size_t i = 0; i < result.len; ++i) {
            assert(result.ptr[i].f0 == points[i + skip].f0);
            assert(result.ptr[i].f1 == points[i + skip].f1);
        }
        rt_vec_fixed_geo_Point2D_free(&result);
        assert(result.ptr == NULL && result.len == 0 && result.cap == 0);
        rt_vec_fixed_geo_Point2D_free(&result);
    }
    rt_Vec_fixed_geo_Point2D empty = fixed_geo_slice_suffix((rt_Slice){ NULL, 0 }, SIZE_MAX);
    assert(empty.len == 0 && empty.ptr == NULL);
    rt_vec_fixed_geo_Point2D_free(&empty);
    rt_vec_fixed_geo_Point2D_free(NULL);
}

int main(void) {
    /* 1. abs_diff_bounded */
    assert(fixed_geo_abs_diff_bounded(42LL, 17LL) == 25ULL);
    assert(fixed_geo_abs_diff_bounded(17LL, 42LL) == 25ULL);
    assert(fixed_geo_abs_diff_bounded(-180000000LL, 180000000LL) == 360000000ULL);
    assert(fixed_geo_abs_diff_bounded(180000000LL, -180000000LL) == 360000000ULL);

    /* 2. dist_sq_micro (exact overflow-free extremes) */
    fixed_geo_Point2D p_min = { -180000000LL, -180000000LL };
    fixed_geo_Point2D p_max = { 180000000LL, 180000000LL };
    assert(fixed_geo_dist_sq_micro(p_min, p_max) == 259200000000000000ULL);
    assert(fixed_geo_dist_sq_micro(p_min, p_min) == 0ULL);

    /* 3. nearest_index */
    fixed_geo_Point2D path[4] = {
        { 0LL, 0LL },
        { 1000LL, 500LL },
        { 2500LL, 2000LL },
        { 4000LL, 3000LL }
    };
    rt_Slice path_slice = { path, 4 };
    fixed_geo_Point2D query = { 2400LL, 1900LL };
    assert(fixed_geo_nearest_index(query, path_slice) == 2);
    assert(fixed_geo_nearest_index(path[0], path_slice) == 0);
    assert(fixed_geo_nearest_index(path[3], path_slice) == 3);

    rt_Slice single = { path, 1 };
    assert(fixed_geo_nearest_index(query, single) == 0);
    const fixed_geo_Point2D tied[] = { { 9, 0 }, { -1, 0 }, { 0, 1 } };
    assert(fixed_geo_nearest_index(path[0], (rt_Slice){ tied, 3 }) == 1);

    /* 4. within_radius (dist_sq(query, path[2]) = 100^2 + 100^2 = 20000) */
    assert(fixed_geo_within_radius(query, path_slice, 20000ULL) == true);
    assert(fixed_geo_within_radius(query, path_slice, 19999ULL) == false);

    fixed_geo_Point2D bad = { -180000001, 0 };
    size_t index = SIZE_MAX;
    bool inside = false;
    assert(!fixed_geo_try_nearest_index(query, NULL, 1, &index));
    assert(!fixed_geo_try_nearest_index(query, path, 0, &index));
    assert(!fixed_geo_try_nearest_index(bad, path, 4, &index));
    assert(!fixed_geo_try_nearest_index(query, &bad, 1, &index));
    assert(!fixed_geo_try_nearest_index(query, path, SIZE_MAX, &index));
    assert(!fixed_geo_try_nearest_index(query, path, 4, NULL));
    assert(index == SIZE_MAX);
    assert(fixed_geo_try_nearest_index(query, path, 4, &index) && index == 2);
    assert(!fixed_geo_try_within_radius(query, path, 0, UINT64_MAX, &inside) && !inside);
    assert(fixed_geo_try_within_radius(query, path, 4, 20000, &inside) && inside);
    assert(fixed_geo_try_within_radius(query, path, 4, 19999, &inside) && !inside);

    /* 5. slice_suffix */
    rt_Vec_fixed_geo_Point2D full = fixed_geo_slice_suffix(path_slice, 0);
    assert(full.len == 4);
    assert(full.ptr[0].f0 == 0LL && full.ptr[3].f0 == 4000LL);
    rt_vec_fixed_geo_Point2D_free(&full);

    rt_Vec_fixed_geo_Point2D tail = fixed_geo_slice_suffix(path_slice, 2);
    assert(tail.len == 2);
    assert(tail.ptr[0].f0 == 2500LL && tail.ptr[0].f1 == 2000LL);
    assert(tail.ptr[1].f0 == 4000LL && tail.ptr[1].f1 == 3000LL);
    rt_vec_fixed_geo_Point2D_free(&tail);

    rt_Vec_fixed_geo_Point2D empty = fixed_geo_slice_suffix(path_slice, 99);
    assert(empty.len == 0);
    rt_vec_fixed_geo_Point2D_free(&empty);

    test_suffix_growth();
    puts("fixed_geo C11 tests passed");
    return 0;
}
