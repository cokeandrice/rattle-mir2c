#ifndef FIXED_GEO_CHECKED_H
#define FIXED_GEO_CHECKED_H

#include "fixed_geo.h"

/*
 * f0 and f1 are x and y in integer micro-units. abs_diff_bounded,
 * dist_sq_micro, nearest_index and within_radius require every coordinate
 * in [-180000000, 180000000]. Both path queries also require len > 0.
 *
 * A nonempty slice must point to len live, aligned, readable Point2D objects
 * for the whole call. The wrappers below can check values, not memory validity.
 * On failure they leave *out unchanged. Output storage must be writable.
 *
 * slice_suffix accepts an empty slice and arbitrary coordinates. Release its
 * owned result once with rt_vec_fixed_geo_Point2D_free(&result).
 */
static inline bool fixed_geo_valid_point(fixed_geo_Point2D p) {
    return p.f0 >= -180000000 && p.f0 <= 180000000
        && p.f1 >= -180000000 && p.f1 <= 180000000;
}

static inline bool fixed_geo_valid_query(fixed_geo_Point2D query,
                                          const fixed_geo_Point2D *path, size_t len) {
    if (!path || !len || len > SIZE_MAX / sizeof(*path) || !fixed_geo_valid_point(query)) {
        return false;
    }
    for (size_t i = 0; i < len; ++i) {
        if (!fixed_geo_valid_point(path[i])) return false;
    }
    return true;
}

static inline bool fixed_geo_try_nearest_index(fixed_geo_Point2D query,
                                               const fixed_geo_Point2D *path,
                                               size_t len, size_t *out) {
    if (!out || !fixed_geo_valid_query(query, path, len)) return false;
    const rt_Slice slice = { path, len };
    *out = fixed_geo_nearest_index(query, slice);
    return true;
}

static inline bool fixed_geo_try_within_radius(fixed_geo_Point2D query,
                                               const fixed_geo_Point2D *path, size_t len,
                                               uint64_t max_dist_sq, bool *out) {
    if (!out || !fixed_geo_valid_query(query, path, len)) return false;
    const rt_Slice slice = { path, len };
    *out = fixed_geo_within_radius(query, slice, max_dist_sq);
    return true;
}

#endif
