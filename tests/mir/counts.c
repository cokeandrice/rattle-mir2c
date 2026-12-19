#include "2counts.h"
#include <assert.h>

int main(void) {
    assert(counts_leading(0) == 8);
    assert(counts_leading(1) == 7);
    assert(counts_leading(128) == 0);
    assert(counts_trailing(0) == 16);
    assert(counts_trailing(32768) == 15);
    assert(counts_ones(-1) == 8);
    assert(counts_ones(-128) == 1);
    assert(counts_long_ones(INT64_MIN) == 1);
    assert(counts_long_ones(-1) == 64);
    assert(counts_word(0) == 64);
    assert(counts_word(1) == 63);
    counts_Vec2 point = counts_point(-8);
    assert(point.f0 == -8 && point.f1 == 7);
    uint8_t byte = 7;
    void *slot = &byte;
    assert(counts_read_slot(&slot) == slot);
    rt_Vec_uint8_t empty = counts_empty();
    assert(empty.len == 0 && empty.cap == 0 && empty.ptr == NULL);
    rt_vec_uint8_t_free(&empty);
    return 0;
}
