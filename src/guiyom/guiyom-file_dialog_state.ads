-- ============================================================================
-- guiyom-file_dialog_state.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Ada.Strings.Wide_Unbounded;
with Interfaces;

package Guiyom.File_Dialog_State is

  -- Internal FDLG-01 state only.  This package is deliberately absent from the
  -- public Ada SDK interface list; Guiyom.Widget.File_Dialog will consume the
  -- proven state later rather than freezing an application API here.

  subtype Generation is Interfaces.Unsigned_64;
  NO_GENERATION      : constant Generation := 0;
  INITIAL_GENERATION : constant Generation := 1;

  -- Filesystem identity is kept separately from display text.  POSIX paths are
  -- exact non-NUL byte strings.  Windows paths are exact non-NUL UTF-16 code
  -- units, including values that are not valid Unicode scalar sequences.  This
  -- avoids reconstructing filesystem identity from a potentially lossy label.
  type Native_Path_Kind is (Posix_Bytes, Windows_UTF16);
  type Native_Path is private;

  function make_posix_path (bytes : String) return Native_Path;
  function make_windows_path (units : Wide_String) return Native_Path;

  function kind_of (path : Native_Path) return Native_Path_Kind;
  function is_empty (path : Native_Path) return Boolean;
  function storage_bytes (path : Native_Path) return Natural;

  function posix_bytes_of (path : Native_Path) return String;
  function windows_units_of (path : Native_Path) return Wide_String;

  MAX_BATCH_ENTRIES    : constant Positive := 128;
  MAX_BATCH_BYTES      : constant Positive := 512 * 1_024;
  MAX_RETAINED_ENTRIES : constant Positive := 4_096;
  MAX_RETAINED_BYTES   : constant Positive := 2 * 1_024 * 1_024;
  MAX_ENTRY_BYTES      : constant Positive := 256 * 1_024;

  type Entry_Kind is (File_Entry, Directory_Entry, Other_Entry);
  type Item is private;

  function make_entry
    (path         : Native_Path;
     display_name : String;
     kind         : Entry_Kind) return Item;

  type Batch is limited private;

  procedure append (self : in out Batch; value : Item);
  procedure clear (self : in out Batch);
  function length (self : Batch) return Natural;
  function retained_bytes (self : Batch) return Natural;

  type Listing_State is
    (Loading, Ready, Failed, Resource_Limited);

  type Batch_Result is
    (Applied, Stale_Generation, Resource_Limit_Reached);

  -- One explicit dialog navigation owner.  It owns no Window, Widget, Session,
  -- worker, callback, or process-global state. A filesystem worker may build a
  -- bounded Batch elsewhere; the owning dialog serializes publication through
  -- its existing LCBS boundary and this generation token before mutating Context.
  type Context is limited private;

  procedure initialize
    (self              : in out Context;
     initial_directory : Native_Path);

  procedure finalize (self : in out Context);

  -- Starts a new directory generation, invalidating every older result.  The
  -- returned generation is carried by later filesystem work/result handoffs.
  function begin_navigation
    (self      : in out Context;
     directory : Native_Path) return Generation;

  function current_generation (self : Context) return Generation;
  function current_directory (self : Context) return Native_Path;
  function get_listing_state (self : Context) return Listing_State;
  function entry_count (self : Context) return Natural;
  function entry_path_at (self : Context; index : Positive) return Native_Path;
  function entry_label_at (self : Context; index : Positive) return String;
  function entry_kind_at (self : Context; index : Positive) return Entry_Kind;

  -- Appends one bounded batch only when its generation is current.  Stale work
  -- is rejected before any size check or state mutation.  A resource-limit hit
  -- clears partial listing data and publishes Resource_Limited rather than
  -- retaining a misleading selectable prefix.
  function apply_batch
    (self             : in out Context;
     generation_token : Generation;
     items            : Batch;
     complete         : Boolean) return Batch_Result;

  -- Publishes a deterministic enumeration failure for the current generation.
  -- False means the generation was stale and no state changed.
  function publish_failure
    (self             : in out Context;
     generation_token : Generation) return Boolean;

  -- Selection is admitted only after the complete listing is Ready.  Zero is
  -- represented by no selection and is not accepted by select_entry.
  procedure select_entry (self : in out Context; index : Positive);
  function selected_index (self : Context) return Natural;
  function selected_entry_path (self : Context) return Native_Path;

  -- Cancellation is terminal for this owner.  It closes new navigation,
  -- releases retained listing data, and makes later batch/failure publication
  -- from any still-carried generation a harmless stale result.
  procedure cancel (self : in out Context);
  function is_cancelled (self : Context) return Boolean;

private

  type Native_Path is record
    kind          : Native_Path_Kind := Posix_Bytes;
    posix_bytes   : Ada.Strings.Unbounded.Unbounded_String;
    windows_units : Ada.Strings.Wide_Unbounded.Unbounded_Wide_String;
  end record;

  type Item is record
    path         : Native_Path;
    display_name : Ada.Strings.Unbounded.Unbounded_String;
    kind         : Entry_Kind := Other_Entry;
    storage      : Natural := 0;
  end record;

  package Entry_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Item);

  type Batch is limited record
    entries : Entry_Vectors.Vector;
    bytes   : Natural := 0;
  end record;

  type Context_State is (Uninitialized, Active, Cancelled);

  type Context is limited record
    state             : Context_State := Uninitialized;
    generation_value  : Generation := NO_GENERATION;
    directory         : Native_Path;
    listing           : Listing_State := Loading;
    entries           : Entry_Vectors.Vector;
    bytes              : Natural := 0;
    selection         : Natural := 0;
  end record;

end Guiyom.File_Dialog_State;
