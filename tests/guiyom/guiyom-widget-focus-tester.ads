-- ============================================================================
-- guiyom-widget-focus-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Focus.Tester is
  -- No transition may be in flight while this test-only frontier is changed.
  procedure set_generation_for_test (self : in out Context; value : Focus_Generation);
  procedure settle_carrier_for_test
    (ticket : in out Guiyom.Widget.Focus_Transition);
end Guiyom.Widget.Focus.Tester;
