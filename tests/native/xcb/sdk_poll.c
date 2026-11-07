/* Isolated SDK consumer: observe host readiness, never read Guiyom descriptors. */
#include <errno.h>
#include <poll.h>
int guiyom_sdk_poll(int fd)
{
    struct pollfd entries[2] = {{fd, POLLIN, 0}, {0, POLLIN, 0}};
    int result = poll(entries, 2, 10);
    if (result < 0) return errno == EINTR ? 0 : -1;
    if ((entries[0].revents | entries[1].revents) & (POLLERR | POLLNVAL))
        return -1;
    if (entries[0].revents & POLLHUP) return -1;
    return ((entries[0].revents & POLLIN) ? 1 : 0) |
           ((entries[1].revents & (POLLIN | POLLHUP)) ? 2 : 0);
}
