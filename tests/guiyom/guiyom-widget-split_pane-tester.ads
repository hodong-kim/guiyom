-- ============================================================================
-- guiyom-widget-split_pane-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Split_Pane.Tester is

  function actual_split_for_test (self : Object'class) return Guiyom.Extent;
  function minimum_split_for_test (self : Object'class) return Guiyom.Extent;
  function maximum_split_for_test (self : Object'class) return Guiyom.Extent;
  function divider_geometry_for_test (self : Object'class) return Guiyom.Rect;
  function divider_hit_geometry_for_test
    (self : Object'class) return Guiyom.Rect;
  function divider_active_for_test (self : Object'class) return Boolean;
  function divider_hovered_for_test (self : Object'class) return Boolean;
  function divider_dragging_for_test (self : Object'class) return Boolean;

  function drag_start_split_for_test (self : Object'class) return Guiyom.Extent;
  function drag_start_pointer_for_test (self : Object'class) return Guiyom.Coord;

end Guiyom.Widget.Split_Pane.Tester;
