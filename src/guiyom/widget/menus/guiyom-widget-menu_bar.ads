-- ============================================================================
-- guiyom-widget-menu_bar.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with Guiyom.Menus;
with Guiyom.Menus.Snapshots;
with Guiyom.Widget.Layout.Row;
with Guiyom.Widget.Window;
with Interfaces;
private with Guiyom.Boundary_Lifetime;

package Guiyom.Widget.Menu_Bar is

  type Object is new Guiyom.Widget.Object with private;

  overriding function border_surface (self : Object)
  return Guiyom.Widget.Border_Surface_Kind
  is (Guiyom.Widget.Inset_Border_Surface);
  type Menu_Bar_Access is access all Object'class;

  -- Builds a menu bar from a menu model.
  function create (model : not null Guiyom.Menus.Menu_Model_Access)
     return Menu_Bar_Access;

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

  overriding procedure on_destroying (self : in out Object);
  overriding procedure on_finalize_owned_resources (self : in out Object);

private

  -- One exact three-header Prepared cache, scoped to this Menu_Bar and
  -- the Window's published boundary; no popup/window authority is cached.
  type Header_Cache is record
    header : Guiyom.Widget.Widget_Access := null;
    label : Guiyom.Widget.Widget_Access := null;
    header_revision : Interfaces.Unsigned_64 := 0;
    label_revision : Interfaces.Unsigned_64 := 0;
  end record;
  type Header_Caches is array (Positive range 1 .. 3) of Header_Cache;

  type Object is new Guiyom.Widget.Object with record
    inner_row : Guiyom.Widget.Layout.Row.Row_Access := null;
    snapshot  : Guiyom.Menus.Snapshots.Snapshot;
    popup_window : Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.NULL_HANDLE;
    prepared_cache_valid : Boolean := False;
    prepared_parent : Guiyom.Widget.Widget_Access := null;
    prepared_boundary : Guiyom.Widget.Widget_Access := null;
    prepared_generation : Guiyom.Boundary_Lifetime.Generation :=
      Guiyom.Boundary_Lifetime.NULL_GENERATION;
    prepared_revision : Interfaces.Unsigned_64 := 0;
    prepared_row : Guiyom.Widget.Widget_Access := null;
    prepared_row_revision : Interfaces.Unsigned_64 := 0;
    prepared_theme_revision : Guiyom.Theme.Revision :=
      Guiyom.Theme.INITIAL_REVISION;
    prepared_scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
    prepared_headers : Header_Caches := [others => <>];
  end record;

end Guiyom.Widget.Menu_Bar;
