-- ============================================================================
-- guiyom-widget-menu_bar-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package Guiyom.Widget.Menu_Bar.Tester is

  -- Mirrors the production root-header Snapshot lookup against the exact
  -- immutable Snapshot owned by self and reports structural entries visited.
  procedure root_position_scan_probe_for_test
    (self     : in out Object'class;
     ordinal  : Positive;
     visited  : out Natural;
     position : out Natural);

end Guiyom.Widget.Menu_Bar.Tester;
