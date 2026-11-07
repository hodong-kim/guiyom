/* Non-installable FreeBSD native failure fixture. */
#include <sys/event.h>
#include <sys/time.h>
#include <errno.h>
#include <stdatomic.h>
#include <stddef.h>

static _Atomic(int) target_descriptor = -1;
static _Atomic(int) remaining_failures = 0;
static _Atomic(int) injected_failures = 0;
static _Atomic(int) actual_delete_successes = 0;

extern int __real_kevent(int, const struct kevent *, int,
                         struct kevent *, int, const struct timespec *);

void guiyom_xcb_cleanup_probe_arm(int fd, int count)
{
    atomic_store(&injected_failures, 0);
    atomic_store(&actual_delete_successes, 0);
    atomic_store(&remaining_failures, count);
    atomic_store(&target_descriptor, fd);
}
int guiyom_xcb_cleanup_probe_failures(void)
{
    return atomic_load(&injected_failures);
}
int guiyom_xcb_cleanup_probe_successes(void)
{
    return atomic_load(&actual_delete_successes);
}
int __wrap_kevent(int queue, const struct kevent *changes, int nchanges,
                  struct kevent *events, int nevents,
                  const struct timespec *timeout)
{
    if (nchanges == 1 && changes != NULL
        && (changes[0].flags & EV_DELETE) != 0
        && (int)changes[0].ident == atomic_load(&target_descriptor)) {
        int left = atomic_load(&remaining_failures);
        while (left > 0) {
            if (atomic_compare_exchange_weak(&remaining_failures, &left,
                                             left - 1)) {
                atomic_fetch_add(&injected_failures, 1);
                errno = EIO;
                return -1;
            }
        }
        int result = __real_kevent(queue, changes, nchanges,
                                   events, nevents, timeout);
        if (result >= 0) {
            atomic_fetch_add(&actual_delete_successes, 1);
        }
        return result;
    }
    return __real_kevent(queue, changes, nchanges, events, nevents, timeout);
}
