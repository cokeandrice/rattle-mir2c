/* Exercise the private capacity checks without allocating enormous arrays. */
#include <assert.h>
#include <setjmp.h>
#include <stdlib.h>

static jmp_buf escape;

static void *unexpected_allocation(void *ptr, size_t size) {
    (void)ptr;
    (void)size;
    longjmp(escape, 2);
}

/* An indirect call keeps MSVC from folding the entire success path away. */
static void *(*volatile test_realloc)(void *, size_t) = unexpected_allocation;
#define abort() longjmp(escape, 1)
#define realloc test_realloc
#include "fixed_geo.c"
#undef realloc
#undef abort

static void expect_rejection(size_t cap) {
    rt_Vec_fixed_geo_Point2D v = { NULL, cap, cap };
    switch (setjmp(escape)) {
        case 0:
            rt_vec_fixed_geo_Point2D_push(&v, (fixed_geo_Point2D){ 0, 0 });
            break;
        case 1:
            return;
    }
    /* A request to realloc means overflow was missed, even if it would fail. */
    assert(0 && "expected rejection before realloc");
}

int main(void) {
    expect_rejection(SIZE_MAX / 2 + 1);
    expect_rejection(SIZE_MAX / sizeof(fixed_geo_Point2D) / 2 + 1);
    return 0;
}
