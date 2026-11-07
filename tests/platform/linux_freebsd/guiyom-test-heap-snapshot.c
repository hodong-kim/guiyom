/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
 * STRICTLY CONFIDENTIAL & PROPRIETARY
 * Optional installed Valgrind client headers; never a production dependency.
 */
#include <errno.h>
#include <stddef.h>
#include <string.h>

#if defined(__has_include)
# if __has_include(<valgrind/valgrind.h>)
#  include <valgrind/valgrind.h>
#  define GUIYOM_TEST_HAS_VALGRIND 1
# endif
#endif

int guiyom_test_heap_snapshot_available(void);
int guiyom_test_heap_snapshot(const char *path);

int guiyom_test_heap_snapshot_available(void)
{
#ifdef GUIYOM_TEST_HAS_VALGRIND
    return RUNNING_ON_VALGRIND != 0;
#else
    return 0;
#endif
}

int guiyom_test_heap_snapshot(const char *path)
{
    if (path == NULL) return EINVAL;
#ifdef GUIYOM_TEST_HAS_VALGRIND
    static const char prefix[] = "detailed_snapshot ";
    char command[4096];
    size_t length = 0;
    if (!RUNNING_ON_VALGRIND) return ENOTSUP;
    while (length < sizeof(command) - sizeof(prefix)) {
        unsigned char value = (unsigned char)path[length];
        if (value == 0) break;
        if (value <= ' ' || value == 127) return EINVAL;
        ++length;
    }
    if (length == 0) return EINVAL;
    if (length == sizeof(command) - sizeof(prefix)) return ENAMETOOLONG;
    memcpy(command, prefix, sizeof(prefix) - 1);
    memcpy(command + sizeof(prefix) - 1, path, length + 1);
    return VALGRIND_MONITOR_COMMAND(command) == 0 ? 0 : EIO;
#else
    return ENOTSUP;
#endif
}
