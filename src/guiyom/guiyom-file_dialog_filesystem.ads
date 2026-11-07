-- ============================================================================
-- guiyom-file_dialog_filesystem.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Strings.Unbounded;
with Guiyom.File_Dialog_State;
with System;

package Guiyom.File_Dialog_Filesystem is

  -- Internal FDLG-03 native directory boundary.  One Cursor owns at most one
  -- native directory handle and one deferred entry.  No process CWD, package
  -- global, worker, cache, or hidden current-directory state is used here.
  type Status is
    (Success,
     Invalid_Path_Kind,
     Invalid_Path,
     Not_Found,
     Not_Directory,
     Access_Denied,
     Resource_Limited,
     Io_Failure);

  type Cursor is limited private;

  -- Produces a readable UTF-8 presentation without changing canonical native
  -- path identity. Invalid POSIX UTF-8 bytes and unpaired Windows UTF-16 units
  -- are escaped in the returned text.
  function display_text
    (path : Guiyom.File_Dialog_State.Native_Path) return String;

  -- Revalidates one exact native path at the OS boundary. Symlinks/reparse
  -- points follow ordinary pathname semantics; the result is a snapshot and
  -- does not claim authority over a later application open.
  procedure query_kind
    (path   : Guiyom.File_Dialog_State.Native_Path;
     kind   : out Guiyom.File_Dialog_State.Entry_Kind;
     result : out Status);

  -- Computes the lexical native parent without consulting or changing process
  -- CWD. `available = False` means `path` is already a native root.
  procedure parent_path
    (path      : Guiyom.File_Dialog_State.Native_Path;
     available : out Boolean;
     parent    : out Guiyom.File_Dialog_State.Native_Path;
     result    : out Status);

  procedure open
    (self      : in out Cursor;
     directory : Guiyom.File_Dialog_State.Native_Path;
     result    : out Status);

  -- Produces at most the FDLG-01 per-batch entry/byte budget.  `complete` is
  -- True only when the native iterator has reached end-of-directory.  The
  -- caller may execute this blocking filesystem operation on any explicitly
  -- owned worker; this package itself owns no task or scheduling authority.
  procedure read_batch
    (self     : in out Cursor;
     items    : in out Guiyom.File_Dialog_State.Batch;
     complete : out Boolean;
     result   : out Status);

  -- Idempotent.  Closing an already exhausted cursor is also accepted.
  procedure close (self : in out Cursor);

  function is_open (self : Cursor) return Boolean;

private

  type Cursor_State is (Closed, Opened, Exhausted);

  type Cursor is limited record
    state          : Cursor_State := Closed;
    native_handle  : System.Address := System.NULL_ADDRESS;
    directory      : Guiyom.File_Dialog_State.Native_Path;
    pending_valid  : Boolean := False;
    pending_path   : Guiyom.File_Dialog_State.Native_Path;
    pending_label  : Ada.Strings.Unbounded.Unbounded_String;
    pending_kind   : Guiyom.File_Dialog_State.Entry_Kind :=
      Guiyom.File_Dialog_State.Other_Entry;
  end record;

end Guiyom.File_Dialog_Filesystem;
