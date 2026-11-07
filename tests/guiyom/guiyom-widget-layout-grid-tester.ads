-- ============================================================================
-- guiyom-widget-layout-grid-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Layout.Grid.Tester is

  function cell_count_for_test (self : in out Object'class) return Natural;

  procedure cell_placement_for_test
    (self     : in out Object'class;
     child    : Guiyom.Widget.Widget_Access;
     found    : out Boolean;
     row      : out Natural;
     col      : out Natural;
     row_span : out Natural;
     col_span : out Natural);

  function row_definition_count_for_test
    (self : in out Object'class) return Natural;
  function col_definition_count_for_test
    (self : in out Object'class) return Natural;
  function spacing_for_test (self : in out Object'class) return Guiyom.Extent;

end Guiyom.Widget.Layout.Grid.Tester;
