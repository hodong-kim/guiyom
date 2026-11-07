-- ============================================================================
-- guiyom-text_input.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Interfaces;

package Guiyom.Text_Input is

  subtype Offset is Interfaces.Unsigned_64;
  subtype Revision is Interfaces.Unsigned_64;
  subtype Activation_Epoch is Interfaces.Unsigned_64;

  NO_REVISION : constant Revision := 0;
  NO_ACTIVATION : constant Activation_Epoch := 0;
  INITIAL_REVISION : constant Revision := 1;
  INITIAL_ACTIVATION : constant Activation_Epoch := 1;

  MAX_TRANSACTION_TEXT_BYTES : constant Offset := 1_048_576;
  MAX_SNAPSHOT_TEXT_BYTES : constant Offset := 1_048_576;
  MAX_TRANSACTION_EDITS : constant Natural := 64;
  MAX_PREEDIT_ATTRIBUTES : constant Natural := 256;

  type Status is
    (Applied,
     -- Previously admitted semantic input is unfinished. No snapshot authority
     -- or mutation is published; ingress must retain ordering until completion.
     Pending,
     Invalid_UTF8,
     Invalid_Range,
     Limit_Exceeded,
     Stale_Revision,
     Stale_Activation,
     Resource_Limited,
     External_Failure);

  type Text_Range is record
    start_offset : Offset := 0;
    end_offset   : Offset := 0;
  end record;

  type Selection is record
    anchor_offset : Offset := 0;
    focus_offset  : Offset := 0;
  end record;

  type Edit is record
    target      : Text_Range;
    replacement : Ada.Strings.Unbounded.Unbounded_String;
  end record;

  package Edit_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Edit);

  type Presentation_Kind is (Underline, Highlight);

  type Presentation is record
    kind         : Presentation_Kind := Underline;
    start_offset : Offset := 0;
    end_offset   : Offset := 0;
  end record;

  package Presentation_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Presentation);

  type Composition is record
    active            : Boolean := False;
    replacement_range : Text_Range;
    selection         : Guiyom.Text_Input.Selection;
    text              : Ada.Strings.Unbounded.Unbounded_String;
    attributes        : Presentation_Vectors.Vector;
  end record;

  type Transaction is record
    expected_revision : Guiyom.Text_Input.Revision := NO_REVISION;
    activation_epoch  : Guiyom.Text_Input.Activation_Epoch := NO_ACTIVATION;
    edits             : Edit_Vectors.Vector;
    selection         : Guiyom.Text_Input.Selection;
    composition       : Guiyom.Text_Input.Composition;
  end record;

  -- Geometry is a derived observation at the snapshot's focused position (or
  -- composition focus), in Window-client logical coordinates. Unavailable
  -- geometry must not be replaced by a stale rectangle from an older layout.
  type Caret_Geometry is record
    available : Boolean := False;
    rectangle : Guiyom.Rect;
  end record;

  -- Snapshot text is one bounded committed-text window. text_start and
  -- document_extent use the canonical global UTF-8 byte domain. Selection is
  -- also global so a selection may span far beyond this bounded window; the
  -- focus/caret must remain inside the window. Transactions use the same global
  -- document domain. A successful producer supplies valid UTF-8 and scalar-
  -- boundary-aligned window/selection endpoints.
  type Snapshot is record
    text             : Ada.Strings.Unbounded.Unbounded_String;
    text_start       : Offset := 0;
    document_extent  : Offset := 0;
    revision         : Guiyom.Text_Input.Revision := NO_REVISION;
    activation_epoch : Guiyom.Text_Input.Activation_Epoch := NO_ACTIVATION;
    selection        : Guiyom.Text_Input.Selection;
    composition      : Guiyom.Text_Input.Composition;
    multiline        : Boolean := False;
    caret            : Caret_Geometry;
  end record;

  -- O(1) structural check for the bounded/global mapping. It verifies the byte
  -- budgets, window/composition containment, selection and caret shape, and
  -- locally observable scalar boundaries. It does not rescan text or attributes;
  -- valid UTF-8, attribute ranges and global scalar-boundary production remain
  -- producer contracts. Composition text has its own transaction-text budget.
  function snapshot_mapping_valid (value : Snapshot) return Boolean;

  -- Converts between the bounded window and canonical global byte domain without
  -- narrowing. False means the snapshot mapping is invalid or the requested
  -- position lies outside the bounded window.
  function snapshot_global_offset
    (value         : Snapshot;
     local_offset  : Offset;
     global_offset : out Offset) return Boolean;

  function snapshot_local_offset
    (value         : Snapshot;
     global_offset : Offset;
     local_offset  : out Offset) return Boolean;

  function validate_transaction_shape (value : Guiyom.Text_Input.Transaction)
  return Status;

  function is_utf8_scalar_boundary
    (text        : String;
     byte_offset : Guiyom.Text_Input.Offset) return Boolean;

  function valid_range
    (text   : String;
     target : Text_Range) return Boolean;

end Guiyom.Text_Input;
