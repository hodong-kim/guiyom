-- ============================================================================
-- guiyom-menus-snapshots.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Containers.Vectors;
with Ada.Strings.Unbounded;
with Guiyom.Actions;

package Guiyom.Menus.Snapshots is

  --! An owned immutable semantic capture of one Menu tree. Labels and topology
  --! are copied; each non-null Action entry owns one independent strong Action
  --! reference until clear. The caller serializes operations on the same
  --! Snapshot; the object does not introduce a second synchronization domain.
  type Snapshot is limited private;

  -- Hard semantic safety ceilings. These are admission limits, not UI
  -- recommendations. Capture rejects one-past input without publishing a
  -- partial Snapshot.
  MAX_ITEMS           : constant Positive := 16_384;
  MAX_DIRECT_CHILDREN : constant Positive := 4_096;
  MAX_NESTING_DEPTH   : constant Positive := 64;
  MAX_LABEL_BYTES     : constant Positive := 4_096;

  --! Captures `model` into an empty Snapshot.
  --!
  --! contract:
  --!   The caller owns the root Menu tree for the duration of this call and
  --!   serializes Menu topology mutation/destruction against capture. Ordinary
  --!   Action state mutation may occur independently.
  --!
  --! notes:
  --!   Traversal is iterative rather than recursive. Every Action reference is
  --!   retained while the owning Menu mutex still protects the observed item.
  --!   Failure clears all already-acquired Action references before propagating.
  procedure capture
    (self  : in out Snapshot;
     model : not null Menu_Model_Access);

  --! Copies one retained Snapshot into an empty destination. Labels, topology,
  --! enabled observations, and Action ownership are duplicated; each non-null
  --! Action acquires one independent strong reference. The caller serializes
  --! both Snapshots for the duration of the copy. Failure clears all references
  --! already acquired by the destination before propagating.
  procedure copy
    (target : in out Snapshot;
     source : Snapshot);

  -- Copies only the descendants of parent_position into target and
  -- remaps that parent to target root position 0. The copied Snapshot remains
  -- independently owning/immutable and may outlive source. Parent position 0
  -- is therefore equivalent to copy.
  procedure copy_subtree
    (target          : in out Snapshot;
     source          : Snapshot;
     parent_position : Natural);

  --! Releases all Action references and makes the Snapshot empty before any
  --! external Action destroy callback is invoked.
  procedure clear (self : in out Snapshot);

  --! Exchanges owned Snapshot storage without retaining/releasing Actions and
  --! without invoking external callbacks. The caller serializes both Snapshots.
  procedure exchange
    (left  : in out Snapshot;
     right : in out Snapshot);

  function is_empty (self : Snapshot) return Boolean;
  function length (self : Snapshot) return Natural;

  function kind_at
    (self  : Snapshot;
     index : Positive) return Item_Kind;

  --! Position 0 denotes the root Menu. A nonzero value names the Submenu entry
  --! that owns this item in the same Snapshot.
  function parent_position_at
    (self  : Snapshot;
     index : Positive) return Natural;

  -- Immutable direct-child topology index. Parent position 0 denotes the
  -- Snapshot root; nonzero positions name Submenu entries. Child ordinal is
  -- one-based within that parent Menu.
  function direct_child_count
    (self            : Snapshot;
     parent_position : Natural) return Natural;

  function direct_child_position_at
    (self            : Snapshot;
     parent_position : Natural;
     child_ordinal   : Positive) return Positive;

  function label_at
    (self  : Snapshot;
     index : Positive) return String;

  --! Captures Action enabled state at snapshot time. Non-Action/null-Action
  --! entries report False.
  function enabled_at
    (self  : Snapshot;
     index : Positive) return Boolean;

  --! Acquires a callback-duration strong reference for an Action entry. The
  --! caller owns the returned reference and must release it. Non-Action or null
  --! Action entries return null.
  procedure retain_action_at
    (self   : Snapshot;
     index  : Positive;
     action : out Guiyom.Actions.Action_Access);

private

  type Snapshot_Item is record
    kind            : Item_Kind := Separator;
    parent_position : Natural := 0;
    label           : Ada.Strings.Unbounded.Unbounded_String;
    action          : Guiyom.Actions.Action_Access := null;
    enabled         : Boolean := False;
  end record;

  package Snapshot_Item_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Snapshot_Item);

  type Child_Range is record
    first_position : Natural := 0;
    count          : Natural := 0;
  end record;

  -- Vector index = parent_position + 1. Index 1 stores root children.
  package Child_Range_Vectors is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Child_Range);

  type Snapshot is limited record
    items        : Snapshot_Item_Vectors.Vector;
    child_ranges : Child_Range_Vectors.Vector;
  end record;

end Guiyom.Menus.Snapshots;
