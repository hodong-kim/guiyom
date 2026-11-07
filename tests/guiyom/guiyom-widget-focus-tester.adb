-- ============================================================================
-- guiyom-widget-focus-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Focus.Tester is
  use type Focus_Generation;
  procedure set_generation_for_test (self : in out Context; value : Focus_Generation) is
  begin
    if value = NO_GENERATION then raise Program_Error; end if;
    self.generation := value;
  end set_generation_for_test;
  procedure settle_carrier_for_test
    (ticket : in out Guiyom.Widget.Focus_Transition) is
  begin
    Guiyom.Widget.settle_focus_transition (ticket);
    Guiyom.Widget.report_focus_failures (ticket);
  exception
    when others =>
      Guiyom.Widget.report_focus_failures (ticket);
      raise;
  end settle_carrier_for_test;
end Guiyom.Widget.Focus.Tester;
