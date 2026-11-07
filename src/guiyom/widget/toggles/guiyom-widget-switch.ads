-- ============================================================================
-- guiyom-widget-switch.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
private with Guiyom.Widget.Check_Radio_Layout;
with Guiyom.Widget.Label;
with Guiyom.Widget.Toggle_Base;

package Guiyom.Widget.Switch is

  type Object is new Guiyom.Widget.Toggle_Base.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Painted_Border_Surface);
  type Switch_Access is access all Object'class;

  function create (text : String := "") return Switch_Access;

  procedure set_text
    (self : in out Object;
     text  : String);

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

  function resolve_layout_parameters
    (definition : Guiyom.Theme.Definition;
     scales : Guiyom.Scale_Set)
  return Guiyom.Widget.Check_Radio_Layout.Layout_Parameters;

  function prepared_owned_label (self : not null Switch_Access)
  return Guiyom.Widget.Label.Label_Access;
  function read_prepared_cache (self : not null Switch_Access)
  return Guiyom.Widget.Check_Radio_Layout.Cache_Stamp;
  procedure write_prepared_cache
    (self : not null Switch_Access; value : Guiyom.Widget.Check_Radio_Layout.Cache_Stamp);

end Guiyom.Widget.Switch;
