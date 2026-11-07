-- ============================================================================
-- guiyom-widget-split_pane-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Split_Pane.Tester is

  function actual_split_for_test (self : Object'class) return Guiyom.Extent is
    (Object(self).actual_split);

  function minimum_split_for_test (self : Object'class) return Guiyom.Extent is
    (Object(self).minimum_split);

  function maximum_split_for_test (self : Object'class) return Guiyom.Extent is
    (Object(self).maximum_split);

  function divider_geometry_for_test (self : Object'class) return Guiyom.Rect is
    (Object(self).divider_geometry);

  function divider_hit_geometry_for_test
    (self : Object'class) return Guiyom.Rect is
    (Object(self).divider_hit_geometry);

  function divider_active_for_test (self : Object'class) return Boolean is
    (Object(self).divider_active);

  function divider_hovered_for_test (self : Object'class) return Boolean is
    (Object(self).divider_hovered);

  function divider_dragging_for_test (self : Object'class) return Boolean is
    (Object(self).divider_dragging);

  function drag_start_split_for_test (self : Object'class) return Guiyom.Extent is
    (Object(self).drag_start_split);

  function drag_start_pointer_for_test (self : Object'class) return Guiyom.Coord is
    (Object(self).drag_start_pointer);

end Guiyom.Widget.Split_Pane.Tester;
