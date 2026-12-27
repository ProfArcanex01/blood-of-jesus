// Smoke test the generated C ABI separately from Blood's internal test harness.
// Exercise all preview combinations and check bytes beyond the output buffer.
#include "core.h"
#include <assert.h>
#include <stdio.h>
#include <string.h>

#define SLICE(a) a, (sizeof(a) / sizeof(*a))
int main(void) {
    uint64_t cfg[19] = {0}, s[7] = {0};
    boj_defaults(SLICE(cfg));
    assert(!blood_last_trap_code() && boj_valid(SLICE(cfg)));
    assert(boj_tick(2, 400, 1, true, SLICE(cfg), SLICE(s)) == 3);
    uint64_t saved[7];
    memcpy(saved, s, sizeof(s));
    for (int k = 0; k < 3; k++) {
        for (int l = 0; l < 6; l++) {
            uint8_t msg[514] = {0}, sample[121] = {0}, title[101] = {0};
            msg[513] = 0x7e;
            uint64_t n = boj_message(k, l, 0, true, msg, 512);
            assert(n && n < 512 && msg[n] == 0 && msg[513] == 0x7e && !blood_last_trap_code());
            assert(boj_example(k, l, sample, 120) > 0 && !blood_last_trap_code());
            assert(boj_label(l, title, 100) > 0 && !blood_last_trap_code());
            assert(boj_message(k, l, 1, false, msg, 1) == 0 && !blood_last_trap_code());
        }
    }
    assert(memcmp(saved, s, sizeof(s)) == 0);
    assert(boj_tick(2, 100, 2, true, SLICE(cfg), SLICE(s)) == 4);
    assert(boj_tick(2, 1300, 3, true, SLICE(cfg), SLICE(s)) == 5);
    assert(boj_tick(2, 1300, 4, true, SLICE(cfg), SLICE(s)) == 0);
    assert(!blood_last_trap_code());
    puts("Blood ABI passed, 18 previews and independent incident state");
}
