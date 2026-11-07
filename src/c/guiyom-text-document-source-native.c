/* ========================================================================== */
/* guiyom-text-document-source-native.c                                       */
/* Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>                        */
/* STRICTLY CONFIDENTIAL & PROPRIETARY                                        */
/* ========================================================================== */
#ifndef _WIN32
#ifndef _POSIX_C_SOURCE
#define _POSIX_C_SOURCE 200809L
#endif
#endif

#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define GUIYOM_TD_SUCCESS 0
#define GUIYOM_TD_INVALID_PATH 1
#define GUIYOM_TD_NOT_FOUND 2
#define GUIYOM_TD_ACCESS_DENIED 3
#define GUIYOM_TD_RESOURCE_LIMITED 4
#define GUIYOM_TD_IO_FAILURE 5
#define GUIYOM_TD_ALREADY_EXISTS 6

#ifdef _WIN32

#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wchar.h>

typedef struct guiyom_text_document_source {
  HANDLE handle;
  CRITICAL_SECTION lock;
  uint64_t size;
} guiyom_text_document_source;

typedef struct guiyom_text_document_output {
  HANDLE handle;
  wchar_t *path;
} guiyom_text_document_output;

static int guiyom_td_map_windows_error(DWORD error) {
  switch (error) {
    case ERROR_FILE_NOT_FOUND:
    case ERROR_PATH_NOT_FOUND:
      return GUIYOM_TD_NOT_FOUND;
    case ERROR_ACCESS_DENIED:
    case ERROR_SHARING_VIOLATION:
      return GUIYOM_TD_ACCESS_DENIED;
    case ERROR_FILE_EXISTS:
    case ERROR_ALREADY_EXISTS:
      return GUIYOM_TD_ALREADY_EXISTS;
    case ERROR_NOT_ENOUGH_MEMORY:
    case ERROR_OUTOFMEMORY:
    case ERROR_TOO_MANY_OPEN_FILES:
    case ERROR_FILENAME_EXCED_RANGE:
    case ERROR_BUFFER_OVERFLOW:
    case ERROR_DISK_FULL:
    case ERROR_HANDLE_DISK_FULL:
      return GUIYOM_TD_RESOURCE_LIMITED;
    default:
      return GUIYOM_TD_IO_FAILURE;
  }
}

static int guiyom_td_windows_is_separator(wchar_t value) {
  return value == L'\\' || value == L'/';
}

static int guiyom_td_windows_is_absolute(
    const wchar_t *path,
    size_t units) {
  if (path == NULL || units < 2) {
    return 0;
  }
  if (units >= 3 &&
      ((path[0] >= L'A' && path[0] <= L'Z') ||
       (path[0] >= L'a' && path[0] <= L'z')) &&
      path[1] == L':' && guiyom_td_windows_is_separator(path[2])) {
    return 1;
  }
  return guiyom_td_windows_is_separator(path[0]) &&
         guiyom_td_windows_is_separator(path[1]);
}

void *guiyom_text_document_source_open_posix(
    const void *path_data,
    size_t path_bytes,
    uint64_t *source_size,
    int *status) {
  (void)path_data;
  (void)path_bytes;
  if (source_size != NULL) {
    *source_size = 0;
  }
  if (status != NULL) {
    *status = GUIYOM_TD_INVALID_PATH;
  }
  return NULL;
}

void *guiyom_text_document_source_open_windows(
    const void *path_data,
    size_t path_units,
    uint64_t *source_size,
    int *status) {
  wchar_t *path = NULL;
  LARGE_INTEGER size;
  guiyom_text_document_source *source = NULL;

  if (status == NULL || source_size == NULL) {
    return NULL;
  }
  *status = GUIYOM_TD_IO_FAILURE;
  *source_size = 0;
  if (path_data == NULL || path_units == 0 ||
      path_units > (SIZE_MAX / sizeof(wchar_t)) - 1) {
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }

  path = (wchar_t *)malloc((path_units + 1) * sizeof(wchar_t));
  if (path == NULL) {
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }
  memcpy(path, path_data, path_units * sizeof(wchar_t));
  path[path_units] = L'\0';
  if (wmemchr(path, L'\0', path_units) != NULL ||
      !guiyom_td_windows_is_absolute(path, path_units)) {
    free(path);
    *status = GUIYOM_TD_INVALID_PATH;
    return NULL;
  }

  source = (guiyom_text_document_source *)calloc(1, sizeof(*source));
  if (source == NULL) {
    free(path);
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }

  source->handle = CreateFileW(
      path,
      GENERIC_READ,
      FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
      NULL,
      OPEN_EXISTING,
      FILE_ATTRIBUTE_NORMAL,
      NULL);
  free(path);
  if (source->handle == INVALID_HANDLE_VALUE) {
    DWORD error = GetLastError();
    free(source);
    *status = guiyom_td_map_windows_error(error);
    return NULL;
  }

  if (!GetFileSizeEx(source->handle, &size) || size.QuadPart < 0) {
    DWORD error = GetLastError();
    CloseHandle(source->handle);
    free(source);
    *status = guiyom_td_map_windows_error(error);
    return NULL;
  }

  InitializeCriticalSection(&source->lock);
  source->size = (uint64_t)size.QuadPart;
  *source_size = source->size;
  *status = GUIYOM_TD_SUCCESS;
  return source;
}

int guiyom_text_document_source_read(
    void *handle,
    uint64_t offset,
    void *target,
    size_t bytes,
    int *status) {
  guiyom_text_document_source *source =
      (guiyom_text_document_source *)handle;
  size_t done = 0;

  if (status == NULL) {
    return 0;
  }
  *status = GUIYOM_TD_IO_FAILURE;
  if (source == NULL || source->handle == INVALID_HANDLE_VALUE ||
      target == NULL || offset > source->size ||
      bytes > source->size - offset) {
    return 0;
  }

  EnterCriticalSection(&source->lock);
  while (done < bytes) {
    LARGE_INTEGER position;
    DWORD chunk;
    DWORD actual = 0;
    size_t remaining = bytes - done;
    position.QuadPart = (LONGLONG)(offset + done);
    if (!SetFilePointerEx(source->handle, position, NULL, FILE_BEGIN)) {
      *status = guiyom_td_map_windows_error(GetLastError());
      LeaveCriticalSection(&source->lock);
      return 0;
    }
    chunk = remaining > 0x7fffffffU ? 0x7fffffffU : (DWORD)remaining;
    if (!ReadFile(
          source->handle,
          (unsigned char *)target + done,
          chunk,
          &actual,
          NULL)) {
      *status = guiyom_td_map_windows_error(GetLastError());
      LeaveCriticalSection(&source->lock);
      return 0;
    }
    if (actual == 0) {
      LeaveCriticalSection(&source->lock);
      return 0;
    }
    done += actual;
  }
  LeaveCriticalSection(&source->lock);
  *status = GUIYOM_TD_SUCCESS;
  return 1;
}

void guiyom_text_document_source_close(void *handle) {
  guiyom_text_document_source *source =
      (guiyom_text_document_source *)handle;
  if (source == NULL) {
    return;
  }
  DeleteCriticalSection(&source->lock);
  if (source->handle != INVALID_HANDLE_VALUE) {
    CloseHandle(source->handle);
  }
  free(source);
}

void *guiyom_text_document_output_create_posix(
    const void *path_data,
    size_t path_bytes,
    int *status) {
  (void)path_data;
  (void)path_bytes;
  if (status != NULL) {
    *status = GUIYOM_TD_INVALID_PATH;
  }
  return NULL;
}

void *guiyom_text_document_output_create_windows(
    const void *path_data,
    size_t path_units,
    int *status) {
  guiyom_text_document_output *output = NULL;
  wchar_t *path = NULL;

  if (status == NULL) {
    return NULL;
  }
  *status = GUIYOM_TD_IO_FAILURE;
  if (path_data == NULL || path_units == 0 ||
      path_units > (SIZE_MAX / sizeof(wchar_t)) - 1) {
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }

  path = (wchar_t *)malloc((path_units + 1) * sizeof(wchar_t));
  if (path == NULL) {
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }
  memcpy(path, path_data, path_units * sizeof(wchar_t));
  path[path_units] = L'\0';
  if (wmemchr(path, L'\0', path_units) != NULL ||
      !guiyom_td_windows_is_absolute(path, path_units)) {
    free(path);
    *status = GUIYOM_TD_INVALID_PATH;
    return NULL;
  }

  output = (guiyom_text_document_output *)calloc(1, sizeof(*output));
  if (output == NULL) {
    free(path);
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }
  output->handle = CreateFileW(
      path,
      GENERIC_WRITE,
      0,
      NULL,
      CREATE_NEW,
      FILE_ATTRIBUTE_NORMAL,
      NULL);
  if (output->handle == INVALID_HANDLE_VALUE) {
    DWORD error = GetLastError();
    free(path);
    free(output);
    *status = guiyom_td_map_windows_error(error);
    return NULL;
  }
  output->path = path;
  *status = GUIYOM_TD_SUCCESS;
  return output;
}

int guiyom_text_document_output_write(
    void *handle,
    const void *data,
    size_t bytes,
    int *status) {
  guiyom_text_document_output *output =
      (guiyom_text_document_output *)handle;
  size_t done = 0;

  if (status == NULL) {
    return 0;
  }
  *status = GUIYOM_TD_IO_FAILURE;
  if (output == NULL || output->handle == INVALID_HANDLE_VALUE ||
      (data == NULL && bytes != 0)) {
    return 0;
  }
  while (done < bytes) {
    DWORD actual = 0;
    size_t remaining = bytes - done;
    DWORD chunk = remaining > 0x7fffffffU ? 0x7fffffffU : (DWORD)remaining;
    if (!WriteFile(
          output->handle,
          (const unsigned char *)data + done,
          chunk,
          &actual,
          NULL)) {
      *status = guiyom_td_map_windows_error(GetLastError());
      return 0;
    }
    if (actual == 0) {
      return 0;
    }
    done += actual;
  }
  *status = GUIYOM_TD_SUCCESS;
  return 1;
}

int guiyom_text_document_output_close(void *handle, int *status) {
  guiyom_text_document_output *output =
      (guiyom_text_document_output *)handle;
  HANDLE file;

  if (status == NULL) {
    return 0;
  }
  *status = GUIYOM_TD_IO_FAILURE;
  if (output == NULL) {
    return 0;
  }
  if (output->handle == INVALID_HANDLE_VALUE) {
    *status = GUIYOM_TD_SUCCESS;
    return 1;
  }
  file = output->handle;
  output->handle = INVALID_HANDLE_VALUE;
  if (!CloseHandle(file)) {
    *status = guiyom_td_map_windows_error(GetLastError());
    return 0;
  }
  *status = GUIYOM_TD_SUCCESS;
  return 1;
}

void guiyom_text_document_output_commit(void *handle) {
  guiyom_text_document_output *output =
      (guiyom_text_document_output *)handle;
  if (output == NULL) {
    return;
  }
  if (output->handle != INVALID_HANDLE_VALUE) {
    CloseHandle(output->handle);
  }
  free(output->path);
  free(output);
}

int guiyom_text_document_output_abort(void *handle, int *status) {
  guiyom_text_document_output *output =
      (guiyom_text_document_output *)handle;
  int cleanup_status = GUIYOM_TD_SUCCESS;

  if (status == NULL) {
    return 0;
  }
  if (output == NULL) {
    *status = GUIYOM_TD_SUCCESS;
    return 1;
  }
  if (output->handle != INVALID_HANDLE_VALUE) {
    HANDLE file = output->handle;
    output->handle = INVALID_HANDLE_VALUE;
    if (!CloseHandle(file)) {
      cleanup_status = guiyom_td_map_windows_error(GetLastError());
    }
  }
  if (output->path != NULL && !DeleteFileW(output->path)) {
    DWORD error = GetLastError();
    if (error != ERROR_FILE_NOT_FOUND && cleanup_status == GUIYOM_TD_SUCCESS) {
      cleanup_status = guiyom_td_map_windows_error(error);
    }
  }
  free(output->path);
  free(output);
  *status = cleanup_status;
  return cleanup_status == GUIYOM_TD_SUCCESS;
}

#else

#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

typedef struct guiyom_text_document_source {
  int descriptor;
  uint64_t size;
} guiyom_text_document_source;

typedef struct guiyom_text_document_output {
  int descriptor;
  char *path;
} guiyom_text_document_output;

static int guiyom_td_map_posix_error(int error) {
  switch (error) {
    case ENOENT:
      return GUIYOM_TD_NOT_FOUND;
    case EACCES:
    case EPERM:
      return GUIYOM_TD_ACCESS_DENIED;
    case EEXIST:
      return GUIYOM_TD_ALREADY_EXISTS;
    case EMFILE:
    case ENFILE:
    case ENOMEM:
    case ENOSPC:
    case EFBIG:
      return GUIYOM_TD_RESOURCE_LIMITED;
#ifdef EDQUOT
    case EDQUOT:
      return GUIYOM_TD_RESOURCE_LIMITED;
#endif
    case ENAMETOOLONG:
    case EINVAL:
      return GUIYOM_TD_INVALID_PATH;
#ifdef EOVERFLOW
    case EOVERFLOW:
      return GUIYOM_TD_RESOURCE_LIMITED;
#endif
    default:
      return GUIYOM_TD_IO_FAILURE;
  }
}

void *guiyom_text_document_source_open_posix(
    const void *path_data,
    size_t path_bytes,
    uint64_t *source_size,
    int *status) {
  char *path = NULL;
  struct stat metadata;
  guiyom_text_document_source *source = NULL;
  int flags = O_RDONLY;

  if (status == NULL || source_size == NULL) {
    return NULL;
  }
  *status = GUIYOM_TD_IO_FAILURE;
  *source_size = 0;
  if (path_data == NULL || path_bytes == 0 || path_bytes == SIZE_MAX) {
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }
  if (((const char *)path_data)[0] != '/' ||
      memchr(path_data, '\0', path_bytes) != NULL) {
    *status = GUIYOM_TD_INVALID_PATH;
    return NULL;
  }

  path = (char *)malloc(path_bytes + 1);
  if (path == NULL) {
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }
  memcpy(path, path_data, path_bytes);
  path[path_bytes] = '\0';

#ifdef O_CLOEXEC
  flags |= O_CLOEXEC;
#endif
  source = (guiyom_text_document_source *)calloc(1, sizeof(*source));
  if (source == NULL) {
    free(path);
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }

  source->descriptor = open(path, flags);
  free(path);
  if (source->descriptor < 0) {
    int error = errno;
    free(source);
    *status = guiyom_td_map_posix_error(error);
    return NULL;
  }
  if (fstat(source->descriptor, &metadata) != 0) {
    int error = errno;
    close(source->descriptor);
    free(source);
    *status = guiyom_td_map_posix_error(error);
    return NULL;
  }
  if (!S_ISREG(metadata.st_mode) || metadata.st_size < 0) {
    close(source->descriptor);
    free(source);
    *status = GUIYOM_TD_INVALID_PATH;
    return NULL;
  }

  source->size = (uint64_t)metadata.st_size;
  *source_size = source->size;
  *status = GUIYOM_TD_SUCCESS;
  return source;
}

void *guiyom_text_document_source_open_windows(
    const void *path_data,
    size_t path_units,
    uint64_t *source_size,
    int *status) {
  (void)path_data;
  (void)path_units;
  if (source_size != NULL) {
    *source_size = 0;
  }
  if (status != NULL) {
    *status = GUIYOM_TD_INVALID_PATH;
  }
  return NULL;
}

int guiyom_text_document_source_read(
    void *handle,
    uint64_t offset,
    void *target,
    size_t bytes,
    int *status) {
  guiyom_text_document_source *source =
      (guiyom_text_document_source *)handle;
  size_t done = 0;

  if (status == NULL) {
    return 0;
  }
  *status = GUIYOM_TD_IO_FAILURE;
  if (source == NULL || source->descriptor < 0 || target == NULL ||
      offset > source->size || bytes > source->size - offset) {
    return 0;
  }
  if (offset > (uint64_t)INT64_MAX) {
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return 0;
  }

  while (done < bytes) {
    ssize_t actual;
    uint64_t absolute = offset + done;
    size_t remaining = bytes - done;
    off_t position = (off_t)absolute;
    if (position < 0 || (uint64_t)position != absolute) {
      *status = GUIYOM_TD_RESOURCE_LIMITED;
      return 0;
    }
    do {
      actual = pread(
          source->descriptor,
          (unsigned char *)target + done,
          remaining,
          position);
    } while (actual < 0 && errno == EINTR);
    if (actual < 0) {
      *status = guiyom_td_map_posix_error(errno);
      return 0;
    }
    if (actual == 0) {
      return 0;
    }
    done += (size_t)actual;
  }

  *status = GUIYOM_TD_SUCCESS;
  return 1;
}

void guiyom_text_document_source_close(void *handle) {
  guiyom_text_document_source *source =
      (guiyom_text_document_source *)handle;
  if (source == NULL) {
    return;
  }
  if (source->descriptor >= 0) {
    close(source->descriptor);
  }
  free(source);
}

void *guiyom_text_document_output_create_posix(
    const void *path_data,
    size_t path_bytes,
    int *status) {
  guiyom_text_document_output *output = NULL;
  char *path = NULL;
  int flags = O_WRONLY | O_CREAT | O_EXCL;

  if (status == NULL) {
    return NULL;
  }
  *status = GUIYOM_TD_IO_FAILURE;
  if (path_data == NULL || path_bytes == 0 || path_bytes == SIZE_MAX) {
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }
  if (((const char *)path_data)[0] != '/' ||
      memchr(path_data, '\0', path_bytes) != NULL) {
    *status = GUIYOM_TD_INVALID_PATH;
    return NULL;
  }

  path = (char *)malloc(path_bytes + 1);
  if (path == NULL) {
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }
  memcpy(path, path_data, path_bytes);
  path[path_bytes] = '\0';
#ifdef O_CLOEXEC
  flags |= O_CLOEXEC;
#endif

  output = (guiyom_text_document_output *)calloc(1, sizeof(*output));
  if (output == NULL) {
    free(path);
    *status = GUIYOM_TD_RESOURCE_LIMITED;
    return NULL;
  }
  output->descriptor = open(path, flags, 0666);
  if (output->descriptor < 0) {
    int error = errno;
    free(path);
    free(output);
    *status = guiyom_td_map_posix_error(error);
    return NULL;
  }
  output->path = path;
  *status = GUIYOM_TD_SUCCESS;
  return output;
}

void *guiyom_text_document_output_create_windows(
    const void *path_data,
    size_t path_units,
    int *status) {
  (void)path_data;
  (void)path_units;
  if (status != NULL) {
    *status = GUIYOM_TD_INVALID_PATH;
  }
  return NULL;
}

int guiyom_text_document_output_write(
    void *handle,
    const void *data,
    size_t bytes,
    int *status) {
  guiyom_text_document_output *output =
      (guiyom_text_document_output *)handle;
  size_t done = 0;

  if (status == NULL) {
    return 0;
  }
  *status = GUIYOM_TD_IO_FAILURE;
  if (output == NULL || output->descriptor < 0 ||
      (data == NULL && bytes != 0)) {
    return 0;
  }
  while (done < bytes) {
    ssize_t actual;
    size_t remaining = bytes - done;
    do {
      actual = write(
          output->descriptor,
          (const unsigned char *)data + done,
          remaining);
    } while (actual < 0 && errno == EINTR);
    if (actual < 0) {
      *status = guiyom_td_map_posix_error(errno);
      return 0;
    }
    if (actual == 0) {
      return 0;
    }
    done += (size_t)actual;
  }
  *status = GUIYOM_TD_SUCCESS;
  return 1;
}

int guiyom_text_document_output_close(void *handle, int *status) {
  guiyom_text_document_output *output =
      (guiyom_text_document_output *)handle;
  int descriptor;

  if (status == NULL) {
    return 0;
  }
  *status = GUIYOM_TD_IO_FAILURE;
  if (output == NULL) {
    return 0;
  }
  if (output->descriptor < 0) {
    *status = GUIYOM_TD_SUCCESS;
    return 1;
  }
  descriptor = output->descriptor;
  output->descriptor = -1;
  if (close(descriptor) != 0) {
    *status = guiyom_td_map_posix_error(errno);
    return 0;
  }
  *status = GUIYOM_TD_SUCCESS;
  return 1;
}

void guiyom_text_document_output_commit(void *handle) {
  guiyom_text_document_output *output =
      (guiyom_text_document_output *)handle;
  if (output == NULL) {
    return;
  }
  if (output->descriptor >= 0) {
    close(output->descriptor);
  }
  free(output->path);
  free(output);
}

int guiyom_text_document_output_abort(void *handle, int *status) {
  guiyom_text_document_output *output =
      (guiyom_text_document_output *)handle;
  int cleanup_status = GUIYOM_TD_SUCCESS;

  if (status == NULL) {
    return 0;
  }
  if (output == NULL) {
    *status = GUIYOM_TD_SUCCESS;
    return 1;
  }
  if (output->descriptor >= 0) {
    int descriptor = output->descriptor;
    output->descriptor = -1;
    if (close(descriptor) != 0) {
      cleanup_status = guiyom_td_map_posix_error(errno);
    }
  }
  if (output->path != NULL && unlink(output->path) != 0 && errno != ENOENT &&
      cleanup_status == GUIYOM_TD_SUCCESS) {
    cleanup_status = guiyom_td_map_posix_error(errno);
  }
  free(output->path);
  free(output);
  *status = cleanup_status;
  return cleanup_status == GUIYOM_TD_SUCCESS;
}

#endif
