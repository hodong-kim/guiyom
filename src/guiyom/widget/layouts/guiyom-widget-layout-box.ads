-- ============================================================================
-- guiyom-widget-layout-box.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;
with Guiyom.Render_Commands;
with Ada.Containers.Vectors;

package Guiyom.Widget.Layout.Box is

  type Orientation_Kind is (Horizontal, Vertical);

  type Object is abstract new Guiyom.Widget.Object with private;
  type Box_Access is access all Object'class;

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

  -- Orientation is a type semantic supplied by concrete Box descendants.
  -- It is intentionally read-only: Row and Column cannot be mutated into one
  -- another after construction.
  function get_orientation (self : Object) return Orientation_Kind is abstract;
  procedure set_spacing
    (self    : in out Object;
     spacing : Guiyom.Extent);

  procedure set_padding
    (self    : in out Object;
     padding : Guiyom.Widget.Layout.Insets);

  procedure set_child_grow_weight
    (self   : in out Object;
     child  : Guiyom.Widget.Widget_Access;
     weight : Natural);

  function get_child_grow_weight
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access) return Natural;

private
  type Child_Layout_Options is record
    grow : Natural := 0;
  end record;

  package Child_Option_Vectors is new Ada.Containers.Vectors
    (index_type   => Positive,
     element_type => Child_Layout_Options);

  MAX_PREPARED_CHILDREN : constant Positive := 256;
  type Prepared_Child_Revision_Array is array
    (Positive range 1 .. MAX_PREPARED_CHILDREN) of Interfaces.Unsigned_64;

  -- child_options is kept index-aligned with the inherited children vector.
  type Object is abstract new Guiyom.Widget.Object with record
    spacing       : Guiyom.Extent := 0;
    padding       : Guiyom.Widget.Layout.Insets :=
      Guiyom.Widget.Layout.ZERO_INSETS;
    child_options : Child_Option_Vectors.Vector;
    menu_column_publication_valid : Boolean := False;
    prepared_cache_valid    : Boolean := False;
    -- A hidden Stack page publishes only its intrinsic measure, not Geometry.
    prepared_measurement_only_valid : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales         : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_boundary       : Guiyom.Widget.Widget_Access := null;
    prepared_generation     : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_child_count : Natural := 0;
    prepared_child_revisions : Prepared_Child_Revision_Array := [others => 0];
  end record;

  procedure validate_child_options_locked (self : Object);

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

end Guiyom.Widget.Layout.Box;
