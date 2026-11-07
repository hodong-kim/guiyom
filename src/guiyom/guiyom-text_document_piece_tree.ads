-- ============================================================================
-- guiyom-text_document_piece_tree.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Finalization;
with Interfaces;

-- Implementation-only ordered piece index for the Text_Document storage owner.
-- This package is deliberately absent from the supported Ada SDK allowlist.
package Guiyom.Text_Document_Piece_Tree is

  subtype Offset is Interfaces.Unsigned_64;

  type Backing_Kind is (Source_Backing, Edit_Backing);
  type Backing_Id is new Interfaces.Unsigned_64;

  NO_BACKING : constant Backing_Id := 0;

  type Piece is private;
  NO_PIECE : constant Piece;

  function make_piece
    (kind           : Backing_Kind;
     backing        : Backing_Id;
     backing_offset : Offset;
     length         : Offset)
  return Piece;

  -- Creates one immutable edit backing and a piece spanning all of it. The
  -- backing is reference-counted by live pieces/read plans and is reclaimed
  -- when the last reference disappears.
  function make_edit_piece
    (backing : Backing_Id;
     text    : String)
  return Piece;

  -- Copies bytes from the immutable backing carried by an edit piece.
  procedure read_edit
    (value          : Piece;
     backing_offset : Offset;
     target         : out String);

  function get_kind (value : Piece) return Backing_Kind;
  function get_backing (value : Piece) return Backing_Id;
  function get_backing_offset (value : Piece) return Offset;
  function get_length (value : Piece) return Offset;
  function is_empty (value : Piece) return Boolean;

  type Context is new Ada.Finalization.Limited_Controlled with private;

  procedure initialize
    (self    : in out Context;
     initial : Piece);

  procedure clear (self : in out Context);

  function is_empty (self : Context) return Boolean;
  function extent (self : Context) return Offset;
  function piece_count (self : Context) return Natural;
  function tree_height (self : Context) return Natural;

  procedure lookup
    (self        : Context;
     position    : Offset;
     found       : out Boolean;
     piece_start : out Offset;
     value       : out Piece);

  type Replacement is private;
  type Replacement_Array is array (Positive range <>) of Replacement;

  function make_replacement
    (start          : Offset;
     removed_length : Offset;
     new_piece      : Piece := NO_PIECE)
  return Replacement;

  -- Replaces [start, start + removed_length) with replacement. NO_PIECE means
  -- deletion only. All required node allocation is completed before mutation.
  procedure replace
    (self           : in out Context;
     start          : Offset;
     removed_length : Offset;
     replacement    : Piece := NO_PIECE);

  -- Applies ordered replacements using sequential ranges. Every range/final
  -- extent is validated and the bounded node budget is allocated before the
  -- authoritative root is changed.
  Batch_Allocation_Failed : exception;

  -- Bounded node reservation for one <=64 replacement batch. Preparation may
  -- allocate; commit consumes only reserved nodes and retains removed subtrees
  -- for reclamation after the caller leaves its publication boundary.
  type Batch_Reservation is limited private;

  procedure prepare_replace_many
    (values      : Replacement_Array;
     reservation : in out Batch_Reservation);

  procedure commit_replace_many
    (self        : in out Context;
     values      : Replacement_Array;
     reservation : in out Batch_Reservation);

  procedure replace_many
    (self   : in out Context;
     values : Replacement_Array);

  -- White-box structural validation used by deterministic storage tests.
  function is_valid (self : Context) return Boolean;

private

  type Edit_Bytes_Access is access String;

  protected type Edit_Reference_Count is
    procedure retain;
    procedure release (last : out Boolean);
  private
    count : Natural := 1;
  end Edit_Reference_Count;

  type Edit_Block_Control is limited record
    references : Edit_Reference_Count;
    data       : Edit_Bytes_Access := null;
  end record;
  type Edit_Block_Access is access Edit_Block_Control;

  type Edit_Block_Reference is new Ada.Finalization.Controlled with record
    control : Edit_Block_Access := null;
  end record;

  overriding procedure adjust (self : in out Edit_Block_Reference);
  overriding procedure finalize (self : in out Edit_Block_Reference);

  type Piece is record
    kind           : Backing_Kind := Source_Backing;
    backing        : Backing_Id := NO_BACKING;
    backing_offset : Offset := 0;
    length         : Offset := 0;
    edit_data      : Edit_Block_Reference;
  end record;

  NO_PIECE : constant Piece := (others => <>);

  type Replacement is record
    start          : Offset := 0;
    removed_length : Offset := 0;
    replacement    : Piece := NO_PIECE;
  end record;

  type Node;
  type Node_Access is access Node;

  type Node is record
    value         : Piece := NO_PIECE;
    left          : Node_Access := null;
    right         : Node_Access := null;
    height        : Natural := 1;
    subtree_bytes : Offset := 0;
    subtree_count : Natural := 1;
  end record;

  type Context is new Ada.Finalization.Limited_Controlled with record
    root : Node_Access := null;
  end record;

  MAX_BATCH_REPLACEMENTS : constant Positive := 64;
  MAX_BATCH_NODES : constant Positive := MAX_BATCH_REPLACEMENTS * 3;
  type Node_Pool is array (Positive range 1 .. MAX_BATCH_NODES) of Node_Access;
  type Removed_Pool is
    array (Positive range 1 .. MAX_BATCH_REPLACEMENTS) of Node_Access;

  type Reservation_State is new Ada.Finalization.Limited_Controlled with record
    nodes         : Node_Pool := [others => null];
    removed       : Removed_Pool := [others => null];
    active_count  : Natural := 0;
    removed_count : Natural := 0;
    ready         : Boolean := False;
  end record;

  type Batch_Reservation is limited record
    state : Reservation_State;
  end record;

  overriding procedure finalize (self : in out Context);
  overriding procedure finalize (self : in out Reservation_State);

end Guiyom.Text_Document_Piece_Tree;
