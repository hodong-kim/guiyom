-- ============================================================================
-- guiyom-widget-layout-flow.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;
with Guiyom.Render_Commands;

package Guiyom.Widget.Layout.Flow is

  type Object is new Guiyom.Widget.Object with private;
  type Flow_Access is access all Object'class;

  function create return Flow_Access;

  -- Uniform horizontal child gap and vertical line gap.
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

  type Object is new Guiyom.Widget.Object with record
    spacing : Guiyom.Extent := 0;
    padding : Guiyom.Widget.Layout.Insets :=
      Guiyom.Widget.Layout.ZERO_INSETS;
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only, prepared_visible : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_theme_revision : Guiyom.Theme.Revision := Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_child_count, prepared_active_count : Natural := 0;
  end record;

end Guiyom.Widget.Layout.Flow;
