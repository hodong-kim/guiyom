-- ============================================================================
-- guiyom-widget-thread_stress_surface.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Thread_Stress_Surface is

  function create return Surface_Access is
  begin
    return new Object;
  end create;

  overriding function on_measure
    (self        : in out Object;
     constraints : Guiyom.Measure_Constraints)
  return Guiyom.Measure_Result
  is
    width : constant Guiyom.Extent := Guiyom.Widget.maximum_or
      (constraints.horizontal, 0);
    height : constant Guiyom.Extent := Guiyom.Widget.maximum_or
      (constraints.vertical, 0);
  begin
    -- Child content still participates in the real measurement path.  The
    -- surface itself occupies the root allocation and does not derive its size
    -- from the stochastic child positions.
    for child of self.children loop
      if child /= null and then child.is_visible then
        child.measure (Guiyom.Widget.loose_constraints (constraints));
      end if;
    end loop;

    return (minimum   => (width => 0, height => 0),
            preferred => (width => width, height => height));
  end on_measure;

  overriding procedure on_arrange
    (self           : in out Object;
     allocated_rect : Guiyom.Rect)
  is
    pragma unreferenced (self, allocated_rect);
  begin
    -- Window owns this surface's allocation.  Worker tasks own child geometry,
    -- so a parent layout pass must not overwrite those coordinates.
    null;
  end on_arrange;

  overriding procedure on_draw
    (self  : in out Object;
     batch : in out Guiyom.Render_Commands.Batch) is
  begin
    self.draw_visible_children (batch);
  end on_draw;

end Guiyom.Widget.Thread_Stress_Surface;
