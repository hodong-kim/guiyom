-- ============================================================================
-- guiyom-widget-menu_view-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with Guiyom.Menus.Snapshots;
with Ada.Containers;
with Ada.Tags;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Widget.Scroll_Viewport;
with Guiyom.Widget.Menu_Item_View;

package body Guiyom.Widget.Menu_View.Tester is

  procedure direct_child_scan_probe_for_test
    (self            : in out Object'class;
     parent_position : Natural;
     visited         : out Natural;
     matched         : out Natural)
  is
    count : constant Natural :=
      Guiyom.Menus.Snapshots.direct_child_count
        (self.snapshot, parent_position);
  begin
    visited := 0;
    matched := 0;

    for child_ordinal in 1 .. count loop
      declare
        index : constant Positive :=
          Guiyom.Menus.Snapshots.direct_child_position_at
            (self.snapshot, parent_position, Positive(child_ordinal));
      begin
        visited := visited + 1;
        if Guiyom.Menus.Snapshots.parent_position_at (self.snapshot, index) =
             parent_position
        then
          matched := matched + 1;
        end if;
      end;
    end loop;
  end direct_child_scan_probe_for_test;

  function snapshot_length_for_test
    (self : in out Object'class) return Natural is
  begin
    return Guiyom.Menus.Snapshots.length (self.snapshot);
  end snapshot_length_for_test;

  procedure query_scroll_cache_for_test
    (self : in out Object'class;
     measurement_current, arrangement_current : out Boolean;
     witness_bytes : out Natural) is
  begin
    Guiyom.Widget.Menu_View.query_scroll_cache_for_test
      (Object(self), measurement_current, arrangement_current, witness_bytes);
  end query_scroll_cache_for_test;


  procedure projection_geometry_for_test
    (self : in out Object'Class; geometry : in out Projection_Geometry;
     install : Boolean := False)
  is
    use type Ada.Containers.Count_Type;
    use type Ada.Tags.Tag;
    use type Guiyom.Protocol.Widget_Lifecycle.State;
    use type Guiyom.Widget.Scroll_Area.Scroll_Area_Access;
    use type Guiyom.Widget.Layout.Box.Box_Access;
    token : Guiyom.Widget.Lock_Token;
    area, viewport, content : Guiyom.Widget.Widget_Access;
    previous : Projection_Geometry;
    function exact (item, parent : Guiyom.Widget.Widget_Access) return Boolean is
      (item /= null and then item.lifecycle_state = Guiyom.Protocol.Widget_Lifecycle.Alive
       and then not item.reclaim_requested and then not item.is_lock_boundary
       and then item.cached_lock_target = token.target and then item.parent = parent);
    function bounds (item : Guiyom.Widget.Widget_Access) return Guiyom.Rect is
      ((item.x, item.y, item.width, item.height));
    procedure set_bounds (item : Guiyom.Widget.Widget_Access; value : Guiyom.Rect) is
    begin
      item.x := value.x; item.y := value.y;
      item.width := value.width; item.height := value.height;
    end set_bounds;
  begin
    self.acquire(token);
    begin
      if self.overflow /= Scroll_Overflow or else self.scroll_area = null or else
         self.inner_col = null or else token.target = null
      then raise Program_Error with "Projection fixture requires exact Scroll menu"; end if;
      area := Guiyom.Widget.Widget_Access(self.scroll_area);
      content := Guiyom.Widget.Widget_Access(self.inner_col);
      if Guiyom.Widget.Object(self).children.length /= 1 or else
         Guiyom.Widget.Object(self).children(1) /= area or else
         not exact(area, self'Unchecked_Access) or else area.children.length /= 3 then
        raise Program_Error with "Projection fixture Area topology changed";
      end if;
      viewport := area.children(1);
      if not exact(viewport, area) or else
         viewport.all'Tag /= Guiyom.Widget.Scroll_Viewport.Object'Tag or else
         viewport.children.length /= 1 or else viewport.children(1) /= content or else
         not exact(content, viewport) or else content.children.length /= 3
      then raise Program_Error with "Projection fixture content topology changed"; end if;
      for index in Projection_Rows'Range loop
        if not exact(content.children(index), content) or else
           content.children(index).all'Tag /= Guiyom.Widget.Menu_Item_View.Object'Tag
        then raise Program_Error with "Projection fixture row topology changed"; end if;
      end loop;
      previous.viewport := bounds(viewport);
      previous.content := bounds(content);
      for index in Projection_Rows'Range loop
        previous.rows(index) := bounds(content.children(index));
      end loop;
      if install then
        set_bounds(viewport, geometry.viewport);
        set_bounds(content, geometry.content);
        for index in Projection_Rows'Range loop
          set_bounds(content.children(index), geometry.rows(index));
        end loop;
      end if;
      geometry := previous;
    exception when others => Guiyom.Widget.release(token); raise; end;
    Guiyom.Widget.release(token);
  end projection_geometry_for_test;

end Guiyom.Widget.Menu_View.Tester;
