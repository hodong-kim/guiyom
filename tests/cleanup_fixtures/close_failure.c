/*
 * Isolated static-link test fixture, never part of Guiyom or normal test links.
 * No mutable global state.  F_DUPFD_CLOEXEC exclusively acquires a live slot;
 * no dup2, externally closed owned fd, or overwritten unrelated descriptor.
 */
#include <errno.h>
#include <fcntl.h>
#include <unistd.h>

enum { failure_fd = 511 };
extern int __real_close(int);

int __wrap_close(int fd)
{
    int result = __real_close(fd);
    if (fd == failure_fd && result == 0) {
        errno = EIO; /* Simulate native failure after the real single close. */
        return -1;
    }
    return result;
}

int guiyom_test_duplicate_close_failure_fd(int fd)
{
    int duplicate;
    if (fd == failure_fd) {
        errno = EBUSY;
        return -1;
    }
    duplicate = fcntl(fd, F_DUPFD_CLOEXEC, failure_fd);
    if (duplicate < 0)
        return -1;
    if (duplicate != failure_fd) {
        int saved_errno = EBUSY;
        (void)__real_close(duplicate); /* Only the newly owned duplicate. */
        errno = saved_errno;
        return -1;
    }
    return duplicate;
}

int guiyom_test_open_close_sentinel(void)
{
    int fd = open("/dev/null", O_RDONLY | O_CLOEXEC);
    int duplicate;
    if (fd < 0)
        return -1;
    if (fd == failure_fd)
        return fd;
    duplicate = guiyom_test_duplicate_close_failure_fd(fd);
    if (__real_close(fd) != 0) {
        int saved_errno = errno;
        if (duplicate >= 0)
            (void)__real_close(duplicate);
        errno = saved_errno;
        return -1;
    }
    return duplicate;
}

int guiyom_test_close_sentinel_is_open(int fd)
{
    return fd == failure_fd && fcntl(fd, F_GETFD) >= 0;
}
