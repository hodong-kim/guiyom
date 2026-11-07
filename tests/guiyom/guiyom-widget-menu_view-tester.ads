-- ============================================================================
-- guiyom-widget-menu_view-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package Guiyom.Widget.Menu_View.Tester is

  -- Mirrors build_direct_items structural discovery against the exact
  -- immutable Snapshot owned by self. No production counter/state is added.
  procedure direct_child_scan_probe_for_test
    (self            : in out Object'class;
     parent_position : Natural;
     visited         : out Natural;
     matched         : out Natural);

  function snapshot_length_for_test
    (self : in out Object'class) return Natural;

  -- Reads the production cache's existing qualified witness; no counters.
  procedure query_scroll_cache_for_test
    (self : in out Object'class;
     measurement_current, arrangement_current : out Boolean;
     witness_bytes : out Natural);


  type Projection_Rows is array (Positive range 1 .. 3) of Guiyom.Rect;
  type Projection_Geometry is record
    viewport, content : Guiyom.Rect := (others => 0);
    rows : Projection_Rows := [others => (others => 0)];
  end record;

  -- Dedicated three-Action-row numeric projection fixture only. Captures
  -- committed geometry; install atomically exchanges only those scalar fields
  -- under the exact shared root. Does not change layout/cache/model authority.
  procedure projection_geometry_for_test
    (self : in out Object'Class; geometry : in out Projection_Geometry;
     install : Boolean := False);

end Guiyom.Widget.Menu_View.Tester;
