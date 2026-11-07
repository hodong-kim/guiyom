-- ============================================================================
-- guiyom-widget-layout-row.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Layout.Box;

package Guiyom.Widget.Layout.Row is

  type Object is new Guiyom.Widget.Layout.Box.Object with private;
  type Row_Access is access all Object;

  function create return Row_Access;

  overriding function get_orientation
    (self : Object) return Guiyom.Widget.Layout.Box.Orientation_Kind;

private
  type Object is new Guiyom.Widget.Layout.Box.Object with null record;

end Guiyom.Widget.Layout.Row;
