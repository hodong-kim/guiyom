-- ============================================================================
-- guiyom-widget-check_box.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
private with Guiyom.Widget.Check_Radio_Layout;
with Guiyom.Widget.Label;
with Guiyom.Widget.Toggle_Base;

package Guiyom.Widget.Check_Box is

  type Object is new Guiyom.Widget.Toggle_Base.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Painted_Border_Surface);
  type Check_Box_Access is access all Object'class;

  function create (text : String) return Check_Box_Access;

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

  type Object is new Guiyom.Widget.Toggle_Base.Object with record
    prepared_cache : Guiyom.Widget.Check_Radio_Layout.Cache_Stamp;
    inner_label : Guiyom.Widget.Label.Label_Access := null;
  end record;

  function prepared_owned_label (self : not null Check_Box_Access)
  return Guiyom.Widget.Label.Label_Access;
  function read_prepared_cache (self : not null Check_Box_Access)
  return Guiyom.Widget.Check_Radio_Layout.Cache_Stamp;
  procedure write_prepared_cache
    (self : not null Check_Box_Access; value : Guiyom.Widget.Check_Radio_Layout.Cache_Stamp);

end Guiyom.Widget.Check_Box;
