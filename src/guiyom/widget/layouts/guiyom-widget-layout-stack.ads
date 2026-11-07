-- ============================================================================
-- guiyom-widget-layout-stack.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;

package Guiyom.Widget.Layout.Stack is

  type Object is new Guiyom.Widget.Object with private;
  type Stack_Access is access all Object'class;

  function create return Stack_Access;

  --! Selects the child displayed by the stack.
  procedure set_visible_child
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access);

  --! Selects the displayed child by its one-based index.
  procedure set_visible_index
    (self  : in out Object;
     index : Positive);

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
  -- Static ceiling keeps the complete hidden-inclusive measurement and
  -- cache witness bounded; it is not an arbitrary Stack API page limit.
  MAX_PREPARED_PAGES : constant := 12;
  type Prepared_Revisions is array (Positive range 1 .. MAX_PREPARED_PAGES)
    of Interfaces.Unsigned_64;
  type Object is new Guiyom.Widget.Object with record
    active_child : Guiyom.Widget.Widget_Access := null;
    -- Prepared accepts 2..12 direct Button pages with at most one known
    -- Overview, Framework, Basics or Progress Column in place of a Button.
    -- A page Scroll/Bar Row requires the original Window's guarded plan.
    -- Hidden descendants contribute measurement, not Geometry; their
    -- direct and deep revisions remain owner-local cache witnesses.
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only : Boolean := False;
    prepared_child_count : Natural := 0;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_child_revisions : Prepared_Revisions := [others => 0];
    prepared_label_revisions : Prepared_Revisions := [others => 0];
    prepared_selected : Guiyom.Widget.Widget_Access := null;
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
  end record;

  overriding procedure on_child_detached_locked
    (self  : in out Object;
     child : Guiyom.Widget.Widget_Access;
     index : Positive);

end Guiyom.Widget.Layout.Stack;
