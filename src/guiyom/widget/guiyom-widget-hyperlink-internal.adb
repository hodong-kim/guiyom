-- ============================================================================
-- guiyom-widget-hyperlink-internal.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package body Guiyom.Widget.Hyperlink.Internal is

  procedure initialize
    (self : in out Guiyom.Widget.Hyperlink.Object'class;
     text : String) is
  begin
    Guiyom.Widget.Hyperlink.initialize_composition (self, text);
  end initialize;

end Guiyom.Widget.Hyperlink.Internal;
