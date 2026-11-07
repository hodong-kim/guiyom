-- ============================================================================
-- guiyom-widget-layout.row.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Layout.Row is

  function create return Row_Access
  is
    res : constant Row_Access := new Object;
  begin
    res.set_visible (True);
    return res;
  end create;

  overriding function get_orientation
    (self : Object) return Guiyom.Widget.Layout.Box.Orientation_Kind
  is
    pragma unreferenced (self);
  begin
    return Guiyom.Widget.Layout.Box.Horizontal;
  end get_orientation;

end Guiyom.Widget.Layout.Row;
