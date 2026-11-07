/* ============================================================================
 * guiyom-wakeup-native.c
 * Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
 * STRICTLY CONFIDENTIAL & PROPRIETARY
 * ============================================================================
 */
#include <errno.h>
#include <fcntl.h>
#include <unistd.h>

#ifndef F_SETNOSIGPIPE
#error "Darwin wakeup requires F_SETNOSIGPIPE"
#endif

static int
set_flag (int fd, int get_command, int set_command, int flag)
{
  int flags = fcntl (fd, get_command);

  if (flags < 0)
    return -1;

  if (fcntl (fd, set_command, flags | flag) < 0)
    return -1;

  return 0;
}

int
guiyom_wakeup_pipe_create (int *read_fd, int *write_fd)
{
  int fds[2];
  int saved_errno;

  if (read_fd == NULL || write_fd == NULL)
    {
      errno = EINVAL;
      return -1;
    }

  if (pipe (fds) != 0)
    return -1;

  if (set_flag (fds[0], F_GETFL, F_SETFL, O_NONBLOCK) != 0 ||
      set_flag (fds[1], F_GETFL, F_SETFL, O_NONBLOCK) != 0 ||
      set_flag (fds[0], F_GETFD, F_SETFD, FD_CLOEXEC) != 0 ||
      set_flag (fds[1], F_GETFD, F_SETFD, FD_CLOEXEC) != 0 ||
      fcntl (fds[1], F_SETNOSIGPIPE, 1) != 0)
    {
      saved_errno = errno;
      (void) close (fds[0]);
      (void) close (fds[1]);
      errno = saved_errno;
      return -1;
    }

  *read_fd = fds[0];
  *write_fd = fds[1];
  return 0;
}
