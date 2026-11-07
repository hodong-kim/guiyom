-- ============================================================================
-- guiyom-widget-text_input_cim-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Widget.Text_Input_Cim.Tester is
  procedure set_focus_probe
    (self      : in out Context;
     probe     : Focus_Probe;
     user_data : System.Address);

  procedure close_admission_for_test (self : in out Context);
end Guiyom.Widget.Text_Input_Cim.Tester;
