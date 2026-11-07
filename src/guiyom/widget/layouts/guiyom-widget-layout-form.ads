-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;
with Ada.Containers.Vectors;
with Guiyom.Render_Commands;

package Guiyom.Widget.Layout.Form is

  -- Dense row topology bound, independent of pixel or text extents.
  MAX_ROWS : constant Positive := 4_096;
  type Cell_Role is (Label_Cell, Value_Cell);

  type Object is new Guiyom.Widget.Object with private;
  type Form_Access is access all Object;

  -- Shared natural label width, with the remaining width assigned to values.
  -- Below the two columns' combined natural requests, the whole Form stacks
  -- each row's label then value. Two-column cells fill their row's common
  -- height; existing child drawing owns text centering, not baseline alignment.
  -- Finite measurement requests the available width used for height-for-width,
  -- respecting this Form's width policy and parent constraints. Unbounded
  -- measurement uses natural columns. Arrange always honors actual allocation.
  function create return Form_Access;

  -- One direct child per row/role. Empty or one-cell rows are valid.
  -- Null and direct self-adoption are rejected before reparenting.
  -- Existing placement of the same child is replaced coherently. An occupied
  -- target belonging to another child is rejected before reparenting.
  -- Generic Widget.add_child is rejected; detach removes only that cell.
  procedure add_cell
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     row   : Positive;
     role  : Cell_Role);

  -- Zero by default: shared column gap, row gap, and stacked label/value gap.
  procedure set_spacing (self : in out Object; spacing : Guiyom.Extent);
  procedure set_padding
    (self : in out Object; padding : Guiyom.Widget.Layout.Insets);

  overriding function on_measure
    (self : in out Object; constraints : Guiyom.Measure_Constraints)
    return Guiyom.Measure_Result;
  overriding procedure on_arrange
    (self : in out Object; allocated_rect : Guiyom.Rect);
  overriding procedure on_draw
    (self : in out Object; batch : in out Guiyom.Render_Commands.Batch);

private
  type Row_Def is array (Cell_Role) of Guiyom.Widget.Widget_Access;
  package Row_Vec is new Ada.Containers.Vectors
    (Index_Type => Positive, Element_Type => Row_Def);

  MAX_PREPARED_CHILDREN : constant Positive := 256;
  type Prepared_Child_Revision_Array is array
    (Positive range 1 .. MAX_PREPARED_CHILDREN) of Interfaces.Unsigned_64;

  type Object is new Guiyom.Widget.Object with record
    rows : Row_Vec.Vector;
    prepared_cache_valid    : Boolean := False;
    prepared_measurement_only : Boolean := False;
    prepared_complete_root_qualified : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales         : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_parent         : Guiyom.Widget.Widget_Access := null;
    prepared_boundary       : Guiyom.Widget.Widget_Access := null;
    prepared_generation     : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_child_count : Natural := 0;
    prepared_child_revisions : Prepared_Child_Revision_Array := [others => 0];

    spacing : Guiyom.Extent := 0;
    padding : Guiyom.Widget.Layout.Insets := ZERO_INSETS;
    pending_child : Guiyom.Widget.Widget_Access := null;
    pending_row : Positive := 1;
    pending_role : Cell_Role := Label_Cell;
  end record;

  overriding procedure validate_child_attachment_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access);
  overriding procedure on_child_attached_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access;
      index : Positive);
  overriding procedure on_child_detached_locked
    (self : in out Object; child : Guiyom.Widget.Widget_Access;
      index : Positive);
end Guiyom.Widget.Layout.Form;
