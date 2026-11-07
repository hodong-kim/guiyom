-- ============================================================================
-- guiyom-widget-progress_bar.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Interfaces;
private with Guiyom.Boundary_Lifetime;
private with Guiyom.Theme;

package Guiyom.Widget.Progress_Bar is

  type Amount is new Interfaces.Unsigned_64;

  type Progress is record
    completed : Amount := 0;
    total     : Amount := 1;
  end record;

  type Object is new Guiyom.Widget.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Painted_Border_Surface);
  type Progress_Bar_Access is access all Object'class;

  function create return Progress_Bar_Access;

  procedure set_progress
    (self  : in out Object;
     value : Progress);

  function get_progress (self : in out Object) return Progress;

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

  function intrinsic_measurement (thickness : Guiyom.Extent)
  return Guiyom.Measure_Result;

  type Object is new Guiyom.Widget.Object with record
    prepared_cache_valid : Boolean := False;
    prepared_measurement_only_valid : Boolean := False;
    prepared_input_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    state : Progress := (completed => 0, total => 1);
  end record;

end Guiyom.Widget.Progress_Bar;
