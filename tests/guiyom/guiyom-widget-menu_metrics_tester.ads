-- ============================================================================
-- guiyom-widget-menu_metrics_tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Menu_Metrics_Tester is

  function direct_child_for_test
    (self  : in out Guiyom.Widget.Object'class;
     index : Positive) return Guiyom.Widget.Widget_Access;

end Guiyom.Widget.Menu_Metrics_Tester;
