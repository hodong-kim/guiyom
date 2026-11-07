/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
 * STRICTLY CONFIDENTIAL & PROPRIETARY
 * Test executable only. Native headers own clock IDs and timespec ABI.
 */
#define _POSIX_C_SOURCE 200809L
#include <errno.h>
#include <limits.h>
#include <time.h>

int guiyom_test_thread_cpu_sample(int resolution, long long *nanoseconds);

int guiyom_test_thread_cpu_sample(int resolution, long long *nanoseconds)
{
    struct timespec value;
    int status;

    if (nanoseconds == NULL || (resolution != 0 && resolution != 1)) {
        return EINVAL;
    }
    *nanoseconds = 0;
    status = resolution
        ? clock_getres(CLOCK_THREAD_CPUTIME_ID, &value)
        : clock_gettime(CLOCK_THREAD_CPUTIME_ID, &value);
    if (status != 0) {
        return errno != 0 ? errno : EIO;
    }
    if (value.tv_sec < 0 || value.tv_nsec < 0
        || value.tv_nsec >= 1000000000L
        || value.tv_sec > (LLONG_MAX - value.tv_nsec) / 1000000000LL) {
        return EOVERFLOW;
    }
    *nanoseconds = (long long)value.tv_sec * 1000000000LL + value.tv_nsec;
    return 0;
}
