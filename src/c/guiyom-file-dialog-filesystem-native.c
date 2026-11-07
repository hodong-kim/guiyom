// ============================================================================
// guiyom-file-dialog-filesystem-native.c
// Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
// STRICTLY CONFIDENTIAL & PROPRIETARY
// ============================================================================

#if !defined(_WIN32)
#define _POSIX_C_SOURCE 200809L
#endif

#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#define GUIYOM_FD_SUCCESS 0
#define GUIYOM_FD_INVALID_PATH_KIND 1
#define GUIYOM_FD_NOT_FOUND 2
#define GUIYOM_FD_NOT_DIRECTORY 3
#define GUIYOM_FD_ACCESS_DENIED 4
#define GUIYOM_FD_RESOURCE_LIMITED 5
#define GUIYOM_FD_IO_FAILURE 6
#define GUIYOM_FD_INVALID_PATH 7

#define GUIYOM_FD_FILE 1
#define GUIYOM_FD_DIRECTORY 2
#define GUIYOM_FD_OTHER 3

#if defined(_WIN32)

#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wchar.h>

typedef struct guiyom_file_dialog_directory_cursor {
  HANDLE handle;
  WIN32_FIND_DATAW data;
  int first_pending;
  int exhausted;
} guiyom_file_dialog_directory_cursor;

static int guiyom_fd_map_windows_error(DWORD error) {
  switch (error) {
    case ERROR_FILE_NOT_FOUND:
    case ERROR_PATH_NOT_FOUND:
      return GUIYOM_FD_NOT_FOUND;
    case ERROR_DIRECTORY:
      return GUIYOM_FD_NOT_DIRECTORY;
    case ERROR_ACCESS_DENIED:
    case ERROR_SHARING_VIOLATION:
      return GUIYOM_FD_ACCESS_DENIED;
    case ERROR_NOT_ENOUGH_MEMORY:
    case ERROR_OUTOFMEMORY:
    case ERROR_TOO_MANY_OPEN_FILES:
    case ERROR_FILENAME_EXCED_RANGE:
    case ERROR_BUFFER_OVERFLOW:
      return GUIYOM_FD_RESOURCE_LIMITED;
    default:
      return GUIYOM_FD_IO_FAILURE;
  }
}

void *guiyom_file_dialog_directory_open(
    int path_kind,
    const void *path_data,
    size_t path_units,
    int *status) {
  wchar_t *path = NULL;
  wchar_t *pattern = NULL;
  DWORD attributes;
  size_t extra;
  guiyom_file_dialog_directory_cursor *cursor = NULL;

  if (status == NULL) {
    return NULL;
  }
  *status = GUIYOM_FD_IO_FAILURE;

  if (path_kind != 1) {
    *status = GUIYOM_FD_INVALID_PATH_KIND;
    return NULL;
  }
  if (path_data == NULL || path_units == 0 ||
      path_units > (SIZE_MAX / sizeof(wchar_t)) - 3) {
    *status = GUIYOM_FD_RESOURCE_LIMITED;
    return NULL;
  }

  path = (wchar_t *)malloc((path_units + 1) * sizeof(wchar_t));
  if (path == NULL) {
    *status = GUIYOM_FD_RESOURCE_LIMITED;
    return NULL;
  }
  memcpy(path, path_data, path_units * sizeof(wchar_t));
  path[path_units] = L'\0';

  attributes = GetFileAttributesW(path);
  if (attributes == INVALID_FILE_ATTRIBUTES) {
    *status = guiyom_fd_map_windows_error(GetLastError());
    free(path);
    return NULL;
  }
  if ((attributes & FILE_ATTRIBUTE_DIRECTORY) == 0) {
    *status = GUIYOM_FD_NOT_DIRECTORY;
    free(path);
    return NULL;
  }

  extra = (path[path_units - 1] == L'\\' || path[path_units - 1] == L'/') ? 1 : 2;
  pattern = (wchar_t *)malloc((path_units + extra + 1) * sizeof(wchar_t));
  if (pattern == NULL) {
    *status = GUIYOM_FD_RESOURCE_LIMITED;
    free(path);
    return NULL;
  }
  memcpy(pattern, path, path_units * sizeof(wchar_t));
  if (extra == 2) {
    pattern[path_units] = L'\\';
    pattern[path_units + 1] = L'*';
  } else {
    pattern[path_units] = L'*';
  }
  pattern[path_units + extra] = L'\0';

  cursor = (guiyom_file_dialog_directory_cursor *)calloc(1, sizeof(*cursor));
  if (cursor == NULL) {
    *status = GUIYOM_FD_RESOURCE_LIMITED;
    free(pattern);
    free(path);
    return NULL;
  }

  cursor->handle = FindFirstFileW(pattern, &cursor->data);
  free(pattern);
  free(path);

  if (cursor->handle == INVALID_HANDLE_VALUE) {
    DWORD error = GetLastError();
    if (error == ERROR_FILE_NOT_FOUND) {
      cursor->first_pending = 0;
      cursor->exhausted = 1;
      *status = GUIYOM_FD_SUCCESS;
      return cursor;
    }
    *status = guiyom_fd_map_windows_error(error);
    free(cursor);
    return NULL;
  }

  cursor->first_pending = 1;
  cursor->exhausted = 0;
  *status = GUIYOM_FD_SUCCESS;
  return cursor;
}

int guiyom_file_dialog_directory_next(
    void *handle,
    void **name_data,
    size_t *name_units,
    int *entry_kind,
    int *status) {
  guiyom_file_dialog_directory_cursor *cursor =
      (guiyom_file_dialog_directory_cursor *)handle;

  if (cursor == NULL || name_data == NULL || name_units == NULL ||
      entry_kind == NULL || status == NULL) {
    if (status != NULL) {
      *status = GUIYOM_FD_IO_FAILURE;
    }
    return -1;
  }

  *name_data = NULL;
  *name_units = 0;
  *entry_kind = GUIYOM_FD_OTHER;
  *status = GUIYOM_FD_SUCCESS;

  if (cursor->exhausted) {
    return 0;
  }

  for (;;) {
    if (cursor->first_pending) {
      cursor->first_pending = 0;
    } else if (!FindNextFileW(cursor->handle, &cursor->data)) {
      DWORD error = GetLastError();
      if (error == ERROR_NO_MORE_FILES) {
        return 0;
      }
      *status = guiyom_fd_map_windows_error(error);
      return -1;
    }

    if ((cursor->data.cFileName[0] == L'.' &&
         cursor->data.cFileName[1] == L'\0') ||
        (cursor->data.cFileName[0] == L'.' &&
         cursor->data.cFileName[1] == L'.' &&
         cursor->data.cFileName[2] == L'\0')) {
      continue;
    }

    *name_data = cursor->data.cFileName;
    *name_units = wcslen(cursor->data.cFileName);
    *entry_kind =
        (cursor->data.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) != 0
            ? GUIYOM_FD_DIRECTORY
            : GUIYOM_FD_FILE;
    return 1;
  }
}

int guiyom_file_dialog_path_query(
    int path_kind,
    const void *path_data,
    size_t path_units,
    int *entry_kind,
    int *status) {
  wchar_t *path;
  DWORD attributes;

  if (entry_kind == NULL || status == NULL) {
    return 0;
  }
  *entry_kind = GUIYOM_FD_OTHER;
  *status = GUIYOM_FD_IO_FAILURE;

  if (path_kind != 1) {
    *status = GUIYOM_FD_INVALID_PATH_KIND;
    return 0;
  }
  if (path_data == NULL || path_units == 0 ||
      path_units > (SIZE_MAX / sizeof(wchar_t)) - 1) {
    *status = GUIYOM_FD_RESOURCE_LIMITED;
    return 0;
  }

  path = (wchar_t *)malloc((path_units + 1) * sizeof(wchar_t));
  if (path == NULL) {
    *status = GUIYOM_FD_RESOURCE_LIMITED;
    return 0;
  }
  memcpy(path, path_data, path_units * sizeof(wchar_t));
  path[path_units] = L'\0';
  attributes = GetFileAttributesW(path);
  free(path);
  if (attributes == INVALID_FILE_ATTRIBUTES) {
    *status = guiyom_fd_map_windows_error(GetLastError());
    return 0;
  }

  *entry_kind =
      (attributes & FILE_ATTRIBUTE_DIRECTORY) != 0
          ? GUIYOM_FD_DIRECTORY
          : GUIYOM_FD_FILE;
  *status = GUIYOM_FD_SUCCESS;
  return 1;
}

void guiyom_file_dialog_directory_close(void *handle) {
  guiyom_file_dialog_directory_cursor *cursor =
      (guiyom_file_dialog_directory_cursor *)handle;
  if (cursor == NULL) {
    return;
  }
  if (cursor->handle != INVALID_HANDLE_VALUE) {
    FindClose(cursor->handle);
  }
  free(cursor);
}

#else

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

typedef struct guiyom_file_dialog_directory_cursor {
  DIR *directory;
} guiyom_file_dialog_directory_cursor;

static int guiyom_fd_map_posix_error(int error) {
  switch (error) {
    case ENOENT:
      return GUIYOM_FD_NOT_FOUND;
    case ENOTDIR:
      return GUIYOM_FD_NOT_DIRECTORY;
    case EACCES:
    case EPERM:
      return GUIYOM_FD_ACCESS_DENIED;
    case ENOMEM:
    case EMFILE:
    case ENFILE:
    case ENAMETOOLONG:
      return GUIYOM_FD_RESOURCE_LIMITED;
    default:
      return GUIYOM_FD_IO_FAILURE;
  }
}

static int guiyom_fd_posix_kind(
    guiyom_file_dialog_directory_cursor *cursor,
    const struct dirent *entry) {
#ifdef DT_DIR
  if (entry->d_type == DT_DIR) {
    return GUIYOM_FD_DIRECTORY;
  }
#endif
#ifdef DT_REG
  if (entry->d_type == DT_REG) {
    return GUIYOM_FD_FILE;
  }
#endif

#if defined(AT_SYMLINK_NOFOLLOW) || defined(AT_FDCWD)
  {
    struct stat metadata;
    if (fstatat(dirfd(cursor->directory), entry->d_name, &metadata, 0) == 0) {
      if (S_ISDIR(metadata.st_mode)) {
        return GUIYOM_FD_DIRECTORY;
      }
      if (S_ISREG(metadata.st_mode)) {
        return GUIYOM_FD_FILE;
      }
    }
  }
#else
  (void)cursor;
#endif

  return GUIYOM_FD_OTHER;
}

void *guiyom_file_dialog_directory_open(
    int path_kind,
    const void *path_data,
    size_t path_units,
    int *status) {
  char *path = NULL;
  guiyom_file_dialog_directory_cursor *cursor = NULL;

  if (status == NULL) {
    return NULL;
  }
  *status = GUIYOM_FD_IO_FAILURE;

  if (path_kind != 0) {
    *status = GUIYOM_FD_INVALID_PATH_KIND;
    return NULL;
  }
  if (path_data == NULL || path_units == 0 || path_units == SIZE_MAX) {
    *status = GUIYOM_FD_RESOURCE_LIMITED;
    return NULL;
  }
  if (((const char *)path_data)[0] != '/') {
    *status = GUIYOM_FD_INVALID_PATH;
    return NULL;
  }

  path = (char *)malloc(path_units + 1);
  if (path == NULL) {
    *status = GUIYOM_FD_RESOURCE_LIMITED;
    return NULL;
  }
  memcpy(path, path_data, path_units);
  path[path_units] = '\0';

  cursor = (guiyom_file_dialog_directory_cursor *)calloc(1, sizeof(*cursor));
  if (cursor == NULL) {
    *status = GUIYOM_FD_RESOURCE_LIMITED;
    free(path);
    return NULL;
  }

  errno = 0;
  cursor->directory = opendir(path);
  free(path);
  if (cursor->directory == NULL) {
    *status = guiyom_fd_map_posix_error(errno);
    free(cursor);
    return NULL;
  }

  *status = GUIYOM_FD_SUCCESS;
  return cursor;
}

int guiyom_file_dialog_directory_next(
    void *handle,
    void **name_data,
    size_t *name_units,
    int *entry_kind,
    int *status) {
  guiyom_file_dialog_directory_cursor *cursor =
      (guiyom_file_dialog_directory_cursor *)handle;
  struct dirent *entry;

  if (cursor == NULL || cursor->directory == NULL || name_data == NULL ||
      name_units == NULL || entry_kind == NULL || status == NULL) {
    if (status != NULL) {
      *status = GUIYOM_FD_IO_FAILURE;
    }
    return -1;
  }

  *name_data = NULL;
  *name_units = 0;
  *entry_kind = GUIYOM_FD_OTHER;
  *status = GUIYOM_FD_SUCCESS;

  for (;;) {
    errno = 0;
    entry = readdir(cursor->directory);
    if (entry == NULL) {
      if (errno == 0) {
        return 0;
      }
      *status = guiyom_fd_map_posix_error(errno);
      return -1;
    }

    if ((entry->d_name[0] == '.' && entry->d_name[1] == '\0') ||
        (entry->d_name[0] == '.' && entry->d_name[1] == '.' &&
         entry->d_name[2] == '\0')) {
      continue;
    }

    *name_data = entry->d_name;
    *name_units = strlen(entry->d_name);
    *entry_kind = guiyom_fd_posix_kind(cursor, entry);
    return 1;
  }
}

int guiyom_file_dialog_path_query(
    int path_kind,
    const void *path_data,
    size_t path_units,
    int *entry_kind,
    int *status) {
  char *path;
  struct stat metadata;

  if (entry_kind == NULL || status == NULL) {
    return 0;
  }
  *entry_kind = GUIYOM_FD_OTHER;
  *status = GUIYOM_FD_IO_FAILURE;

  if (path_kind != 0) {
    *status = GUIYOM_FD_INVALID_PATH_KIND;
    return 0;
  }
  if (path_data == NULL || path_units == 0 || path_units == SIZE_MAX) {
    *status = GUIYOM_FD_RESOURCE_LIMITED;
    return 0;
  }
  if (((const char *)path_data)[0] != '/') {
    *status = GUIYOM_FD_INVALID_PATH;
    return 0;
  }

  path = (char *)malloc(path_units + 1);
  if (path == NULL) {
    *status = GUIYOM_FD_RESOURCE_LIMITED;
    return 0;
  }
  memcpy(path, path_data, path_units);
  path[path_units] = '\0';
  if (stat(path, &metadata) != 0) {
    int error = errno;
    free(path);
    *status = guiyom_fd_map_posix_error(error);
    return 0;
  }
  free(path);

  if (S_ISDIR(metadata.st_mode)) {
    *entry_kind = GUIYOM_FD_DIRECTORY;
  } else if (S_ISREG(metadata.st_mode)) {
    *entry_kind = GUIYOM_FD_FILE;
  } else {
    *entry_kind = GUIYOM_FD_OTHER;
  }
  *status = GUIYOM_FD_SUCCESS;
  return 1;
}

void guiyom_file_dialog_directory_close(void *handle) {
  guiyom_file_dialog_directory_cursor *cursor =
      (guiyom_file_dialog_directory_cursor *)handle;
  if (cursor == NULL) {
    return;
  }
  if (cursor->directory != NULL) {
    closedir(cursor->directory);
  }
  free(cursor);
}

#endif
