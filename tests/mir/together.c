#include <assert.h>
#ifdef REVERSE
#include "alpha_beta.h"
#include "alpha-beta.h"
#else
#include "alpha-beta.h"
#include "alpha_beta.h"
#endif
#include "alpha-beta.h"
#include "alpha_beta.h"

int main(void) {
    rt_Vec_uint8_t a = counts_empty();
    rt_Vec_uint8_t b = bytes_one(42);
    assert(a.len == 0 && b.len == 1 && b.ptr[0] == 42);
    rt_vec_uint8_t_free(&a);
    rt_vec_uint8_t_free(&b);
    assert(!a.ptr && !b.ptr && !b.len && !b.cap);
    return 0;
}
