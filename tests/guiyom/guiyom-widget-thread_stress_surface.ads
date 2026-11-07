-- ============================================================================
-- guiyom-widget-thread_stress_surface.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;

package Guiyom.Widget.Thread_Stress_Surface is

  -- Test-only root content that participates in normal layout invalidation
  -- while preserving the manually assigned geometry of stress-test children.
  type Object is new Guiyom.Widget.Object with private;
  type Surface_Access is access all Object;

  function create return Surface_Access;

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

  type Object is new Guiyom.Widget.Object with null record;

end Guiyom.Widget.Thread_Stress_Surface;
