-- ============================================================================
-- guiyom-widget-layout-grid.ads
-- Copyright (c) 2023-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Ada.Containers.Vectors;
with Interfaces;
private with Guiyom.Theme;
private with Guiyom.Boundary_Lifetime;

package Guiyom.Widget.Layout.Grid is

  -- Explicit dense implicit-track admission bound.  This caps Grid-local
  -- O(track) layout work and endpoint/definition storage; it is unrelated to
  -- render-target or pixel extents.
  MAX_TRACKS_PER_AXIS : constant Positive := 4_096;

  type Object is new Guiyom.Widget.Object with private;
  type Grid_Access is access all Object;

  function create return Grid_Access;

  -- Track indices are dense implicit positions in 1 .. MAX_TRACKS_PER_AXIS.
  -- An unconfigured track has weight 1. A zero-weight track receives no
  -- proportional share while any participating track has positive weight; if
  -- every participating weight on an axis is zero, tracks share space equally.
  -- Configures the proportional distribution weight of a specific row.
  procedure set_row_weight
    (self   : in out Object;
     index  : Positive;
     weight : Natural);

  -- Configures the proportional distribution weight of a specific column.
  procedure set_column_weight
    (self   : in out Object;
     index  : Positive;
     weight : Natural);

  -- Grid children require one explicit cell placement. Generic
  -- Widget.add_child is rejected before any reparenting side effect; use
  -- add_cell instead.
  -- Assigns a widget to a designated cell with optional span metrics.
  procedure add_cell
    (self        : in out Object;
     child       : Guiyom.Widget.Widget_Access;
     row         : Positive;
     column      : Positive;
     row_span    : Positive := 1;
     column_span : Positive := 1);

  -- Specifies the uniform spatial gap between grid cells.
  procedure set_spacing
    (self    : in out Object;
     spacing : Guiyom.Extent);

  procedure set_padding
    (self    : in out Object;
     padding : Guiyom.Widget.Layout.Insets);

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect);

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch);

private

  type Sum_Arr is array (Natural range <>) of Guiyom.Coord;
  type Sum_Ptr is access all Sum_Arr;

  type Track_Def is record
    weight : Natural := 1;
  end record;

  package Track_Vec is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Track_Def);

  type Cell_Def is record
    widget   : Guiyom.Widget.Widget_Access;
    row      : Positive;
    col      : Positive;
    row_span : Positive;
    col_span : Positive;
  end record;

  package Cell_Vec is new Ada.Containers.Vectors
    (Index_Type   => Positive,
     Element_Type => Cell_Def);

  type Object is new Guiyom.Widget.Object with record
    row_defs : Track_Vec.Vector;
    col_defs : Track_Vec.Vector;
    cells    : Cell_Vec.Vector;
    spacing  : Guiyom.Extent := 0;
    padding  : Guiyom.Widget.Layout.Insets :=
      Guiyom.Widget.Layout.ZERO_INSETS;
    col_ends : Sum_Ptr := null;
    row_ends : Sum_Ptr := null;
    -- Prepared presentation cache is a revision/generation witness only.
    -- No retained child pointer survives a settled Window candidate.
    prepared_cache_valid : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_visible : Boolean := False;
    prepared_measurement_only : Boolean := False;

    -- One private candidate used only while add_cell owns this Grid's exact
    -- structural LCBS boundary.  It is never published as committed topology.
    pending_cell       : Cell_Def :=
      (widget => null, row => 1, col => 1, row_span => 1, col_span => 1);
    pending_cell_valid : Boolean := False;
  end record;

  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access);

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

  overriding procedure on_finalize_owned_resources (self : in out Object);

end Guiyom.Widget.Layout.Grid;
