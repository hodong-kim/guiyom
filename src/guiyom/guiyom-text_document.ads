-- ============================================================================
-- guiyom-text_document.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Finalization;
with Ada.Strings.Unbounded;
with Interfaces;
private with Guiyom.Text_Document_Piece_Tree;
private with System;

-- Headless file-scale text authority. This package is implementation-only until
-- the Text Editor contract is proven and is deliberately absent from the
-- Ada SDK allowlist.
package Guiyom.Text_Document is

  subtype Offset is Interfaces.Unsigned_64;
  subtype Revision is Interfaces.Unsigned_64;

  NO_REVISION      : constant Revision := 0;
  INITIAL_REVISION : constant Revision := 1;

  MAX_READ_BYTES             : constant Offset := 1_048_576;
  MAX_READ_SPANS             : constant Positive := 256;
  MAX_TRANSACTION_TEXT_BYTES : constant Offset := 1_048_576;
  MAX_TRANSACTION_EDITS      : constant Positive := 64;
  MAX_LINE_ANCHORS           : constant Positive := 256;

  type Status is
    (Success,
     Closed,
     Invalid_State,
     Invalid_Path,
     Not_Found,
     Access_Denied,
     Resource_Limited,
     Io_Failure,
     Already_Exists,
     Invalid_Range,
     Invalid_UTF8,
     Limit_Exceeded,
     Stale_Revision);

  -- Context is the serialized owner-side admission handle. Its open/close/Hold
  -- admission operations are invoked by that owner; admitted Holds are the
  -- lifetime-safe values that may cross into deferred/asynchronous work.
  type Context is new Ada.Finalization.Limited_Controlled with private;
  type Hold is limited private;

  type Edit is record
    start_offset : Offset := 0;
    end_offset   : Offset := 0;
    replacement  : Ada.Strings.Unbounded.Unbounded_String;
  end record;

  type Edit_Array is array (Positive range <>) of Edit;
  type Boundary_Array is array (Natural range <>) of Offset;

  -- One-shot prepared mutation. All source reads, UTF-8/boundary validation,
  -- immutable edit backing construction, and bounded piece-tree node
  -- reservation complete before commit. Commit revalidates exact document
  -- authority and publishes without source I/O or node allocation.
  type Prepared_Edits is limited private;

  procedure prepare_edits
    (self                : in out Hold;
     expected_revision   : Revision;
     edits               : Edit_Array;
     required_boundaries : Boundary_Array;
     prepared            : in out Prepared_Edits;
     result              : out Status);

  procedure commit_prepared_edits
    (self     : in out Hold;
     prepared : in out Prepared_Edits;
     result   : out Status);

  -- Nonblocking document-gate admission for cross-authority publication.
  -- When available is False no mutation occurred, prepared remains ready,
  -- and result is Success. Callers may release their other authority and
  -- retry. When available is True, result is the actual commit outcome.
  procedure try_commit_prepared_edits
    (self      : in out Hold;
     prepared  : in out Prepared_Edits;
     available : out Boolean;
     result    : out Status);

  -- Native paths retain exact identity: POSIX accepts exact non-NUL bytes and
  -- Windows accepts exact non-NUL UTF-16 code units. Relative paths are
  -- rejected.
  -- Open performs no source-content read or whole-file validation/indexing.
  procedure open_posix
    (self   : in out Context;
     path   : String;
     result : out Status);

  procedure open_windows
    (self   : in out Context;
     path   : Wide_String;
     result : out Status);

  -- Idempotent. Closing stops new Hold admission and releases the Context
  -- owner.
  -- Already-admitted Holds retain the immutable source/control lifetime until
  -- they are released.
  procedure close (self : in out Context);

  function is_open (self : Context) return Boolean;

  procedure acquire_hold
    (self   : Context;
     target : in out Hold;
     result : out Status);

  -- Retains an independent document-operation authority from an already-
  -- admitted Hold. This is the bounded deferred-work handoff used when the
  -- Context owner may close while admitted work continues. The target must be
  -- inactive.
  procedure acquire_hold
    (self   : Hold;
     target : in out Hold;
     result : out Status);

  -- Independent Holds may be used by independent operations. Calls through one
  -- Hold, including mutation and release/finalization, remain serialized by that
  -- Hold owner. Document mutation itself remains serialized by the document gate.
  procedure release (self : in out Hold);
  function is_active (self : Hold) return Boolean;

  function extent (self : Hold) return Offset;
  function current_revision (self : Hold) return Revision;
  function is_dirty (self : Hold) return Boolean;

  -- Materializes the expected revision to a new distinct destination. The
  -- destination must not already exist. Output is emitted through the same bounded
  -- read opportunities used by ordinary document reads. Any read/write/stale
  -- failure aborts the new destination and leaves dirty state unchanged. `result`
  -- preserves the primary outcome; `cleanup_result` separately reports abort
  -- close/delete cleanup. Success clears dirty state only if the expected revision
  -- remains authoritative.
  procedure materialize_posix
    (self              : in out Hold;
     expected_revision : Revision;
     path              : String;
     result            : out Status;
     cleanup_result    : out Status);

  procedure materialize_windows
    (self              : in out Hold;
     expected_revision : Revision;
     path              : Wide_String;
     result            : out Status;
     cleanup_result    : out Status);

  -- Ordered edits use sequential coordinates: each range is interpreted after
  -- every preceding edit in the same array. The complete transaction is
  -- validated and allocated before the authoritative root/revision changes.
  procedure apply_edits
    (self              : in out Context;
     expected_revision : Revision;
     edits             : Edit_Array;
     result            : out Status);

  -- An admitted Hold retains the same document mutation authority after owner
  -- admission closes. Mutation remains serialized by the document structural
  -- gate and guarded by expected_revision.
  procedure apply_edits
    (self              : in out Hold;
     expected_revision : Revision;
     edits             : Edit_Array;
     result            : out Status);

  procedure replace_range
    (self              : in out Context;
     expected_revision : Revision;
     start_offset      : Offset;
     end_offset        : Offset;
     replacement       : String;
     result            : out Status);

  procedure replace_range
    (self              : in out Hold;
     expected_revision : Revision;
     start_offset      : Offset;
     end_offset        : Offset;
     replacement       : String;
     result            : out Status);

  -- Reads a prefix of the requested logical range. One call publishes at most
  -- MAX_READ_BYTES and consumes at most MAX_READ_SPANS piece descriptors. A
  -- successful incomplete result continues at next_offset with the remaining
  -- requested range. Failure publishes no partial bytes.
  procedure read
    (self              : in out Hold;
     start             : Offset;
     requested_bytes   : Offset;
     data              : out Ada.Strings.Unbounded.Unbounded_String;
     next_offset       : out Offset;
     captured_revision : out Revision;
     complete          : out Boolean;
     result            : out Status);

  type Line_Anchor_Array is array (1 .. MAX_LINE_ANCHORS) of Offset;

  -- Discovers logical line starts after LF bytes within one bounded read
  -- opportunity. The caller already owns `start` as a known semantic anchor;
  -- returned anchors are global byte offsets immediately after each LF.
  -- One call scans at most MAX_READ_BYTES / MAX_READ_SPANS and publishes at
  -- most MAX_LINE_ANCHORS anchors. `next_offset` continues incomplete work.
  procedure discover_line_starts
    (self              : in out Hold;
     start             : Offset;
     requested_bytes   : Offset;
     anchors           : out Line_Anchor_Array;
     anchor_count      : out Natural;
     next_offset       : out Offset;
     captured_revision : out Revision;
     complete          : out Boolean;
     result            : out Status);

  -- Discovers logical line starts before the exclusive `before` byte
  -- boundary. Returned anchors are ordered nearest-first while scanning toward
  -- byte zero. One call reads only the suffix adjacent to `before`, bounded by
  -- MAX_READ_BYTES / MAX_READ_SPANS and MAX_LINE_ANCHORS. If byte zero is
  -- reached and anchor capacity remains, 0 is published as the first logical
  -- line start. An incomplete call returns the next exclusive upper boundary
  -- in `next_offset`; repeating from that offset continues without rescanning
  -- the already-inspected suffix.
  procedure discover_previous_line_starts
    (self              : in out Hold;
     before            : Offset;
     anchors           : out Line_Anchor_Array;
     anchor_count      : out Natural;
     next_offset       : out Offset;
     captured_revision : out Revision;
     complete          : out Boolean;
     result            : out Status);

  -- Checks one global logical byte position without materializing the document.
  -- Invalid_UTF8 means the scalar(s) required to decide the boundary are
  -- malformed; Success with is_boundary=False means the position lies inside a
  -- valid scalar.
  procedure validate_scalar_boundary
    (self              : in out Hold;
     position          : Offset;
     is_boundary       : out Boolean;
     captured_revision : out Revision;
     result            : out Status);

private

  package Piece_Tree renames Guiyom.Text_Document_Piece_Tree;

  SOURCE_BACKING : constant Piece_Tree.Backing_Id := 1;
  MAX_NATIVE_PATH_BYTES : constant Natural := 256 * 1_024;
  MAX_NATIVE_PATH_UNITS : constant Natural := MAX_NATIVE_PATH_BYTES / 2;

  type Source_Kind is (No_Source, Native_Source, Synthetic_Source);

  type Source_State is limited record
    kind       : Source_Kind := No_Source;
    handle     : System.Address := System.NULL_ADDRESS;
    size       : Offset := 0;
    pattern    : Ada.Strings.Unbounded.Unbounded_String;
    fail_reads : Boolean := False;
  end record;

  protected type Lifetime_Gate is
    procedure retain (result : out Status);
    -- Existing retained references may derive another bounded reference after
    -- owner admission closes. `references = 0` remains impossible for a live
    -- caller and exhaustion is explicit.
    procedure retain_reference (result : out Status);
    procedure close_owner (last : out Boolean);
    procedure release_reference (last : out Boolean);
    entry lock;
    procedure try_lock (acquired : out Boolean);
    procedure unlock;
  private
    references : Natural := 1;
    accepting  : Boolean := True;
    locked     : Boolean := False;
  end Lifetime_Gate;

  type Control is limited record
    lifetime : Lifetime_Gate;
    source   : Source_State;
    pieces            : Piece_Tree.Context;
    revision_value    : Revision := INITIAL_REVISION;
    next_edit_backing : Piece_Tree.Backing_Id :=
      Piece_Tree.Backing_Id'Succ (SOURCE_BACKING);
    dirty             : Boolean := False;
  end record;
  type Control_Access is access Control;

  type Context is new Ada.Finalization.Limited_Controlled with record
    control : Control_Access := null;
  end record;

  type Hold_State is new Ada.Finalization.Limited_Controlled with record
    control : Control_Access := null;
  end record;

  type Hold is limited record
    state : Hold_State;
  end record;

  type Prepared_Edits is limited record
    reservation       : Piece_Tree.Batch_Reservation;
    operations        :
      Piece_Tree.Replacement_Array (1 .. MAX_TRANSACTION_EDITS);
    operation_count   : Natural := 0;
    expected_revision : Revision := NO_REVISION;
    initial_backing   : Piece_Tree.Backing_Id := Piece_Tree.NO_BACKING;
    final_backing     : Piece_Tree.Backing_Id := Piece_Tree.NO_BACKING;
    original_extent   : Offset := 0;
    ready             : Boolean := False;
  end record;

  type Read_Span is record
    piece_value    : Piece_Tree.Piece := Piece_Tree.NO_PIECE;
    backing_offset : Offset := 0;
    length         : Natural := 0;
  end record;

  type Read_Span_Array is array (1 .. MAX_READ_SPANS) of Read_Span;

  type Read_Plan is record
    revision_value : Revision := NO_REVISION;
    start_offset   : Offset := 0;
    next_offset    : Offset := 0;
    output_bytes   : Natural := 0;
    span_count     : Natural := 0;
    complete       : Boolean := False;
    spans          : Read_Span_Array;
  end record;

  overriding procedure finalize (self : in out Context);
  overriding procedure finalize (self : in out Hold_State);

  procedure capture_read_plan
    (self            : Hold;
     start           : Offset;
     requested_bytes : Offset;
     plan            : out Read_Plan;
     result          : out Status);

  -- Synthetic source construction is intentionally private test/storage
  -- plumbing.
  procedure open_synthetic
    (self       : in out Context;
     source_size : Offset;
     pattern    : String;
     fail_reads : Boolean;
     result     : out Status);

end Guiyom.Text_Document;
