-- ============================================================================
-- guiyom-widget-frame.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
private with Interfaces;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;

package Guiyom.Widget.Frame is

  type Object is new Guiyom.Widget.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Inset_Border_Surface);
  type Frame_Access is access all Object'class;

  -- A nonfocusable, non-scrolling decoration container. Attach at most one
  -- child with Widget.add_child; detach it with Widget.remove_child.
  -- The ordinary parent-child ownership contract applies. An occupied Frame
  -- rejects a different child before detaching that child's existing parent.
  -- Explicit shared-contour composition: the child uses the full bounds and
  -- the captured Frame contour paints after it. The default keeps border inset
  -- and Frame-before-child painting. This option is immutable after creation;
  -- it adds no clipping, scrolling, hit-test expansion or child-type inference.
  function create (full_bounds_child : Boolean := False) return Frame_Access;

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
  -- Shared pointer-free arithmetic for legacy and prepared layout.
  type Layout_Parameters is record
    border : Guiyom.Extent := 0;
    inset : Guiyom.Extent := 0;
  end record;
  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition;
     policy : Guiyom.Widget.Border_Policy;
     full_bounds_child : Boolean) return Layout_Parameters;
  function intrinsic_measurement
    (parameters : Layout_Parameters;
     child_result : Guiyom.Measure_Result) return Guiyom.Measure_Result;
  function child_allocation
    (parameters : Layout_Parameters;
     allocation : Guiyom.Rect) return Guiyom.Rect;

  type Object is new Guiyom.Widget.Object with record
    full_bounds_child : Boolean := False;
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_child_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    -- Nonowning identities: dereference only after fresh whole-root admission.
    prepared_child : Guiyom.Widget.Widget_Access := null;
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_child_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
  end record;

  overriding procedure validate_child_attachment_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access);

  overriding procedure on_child_attached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

end Guiyom.Widget.Frame;
