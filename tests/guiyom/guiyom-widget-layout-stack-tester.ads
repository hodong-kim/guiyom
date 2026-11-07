-- ============================================================================
-- guiyom-widget-layout-stack-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Layout.Stack.Tester is

  function active_child_is_for_test
    (self  : in out Object'class;
     child : Guiyom.Widget.Widget_Access) return Boolean;

end Guiyom.Widget.Layout.Stack.Tester;
