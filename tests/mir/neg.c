#include "neg.h"
#include <assert.h>

int main(void) {
    assert(neg_neg_i8(7) == -7);
    assert(neg_neg_i8(-7) == 7);
    assert(neg_neg_i8(0) == 0);
    assert(neg_neg_i32(12345) == -12345);
    assert(neg_neg_i32(-12345) == 12345);
    assert(neg_neg_i32(0) == 0);
    assert(neg_neg_i64(123456789LL) == -123456789LL);
    assert(neg_neg_i64(-987654321LL) == 987654321LL);
    assert(neg_neg_i64(0LL) == 0LL);
    assert(neg_abs_diff_neg(10LL, 25LL) == 15LL);
    assert(neg_abs_diff_neg(25LL, 10LL) == 15LL);
    return 0;
}
