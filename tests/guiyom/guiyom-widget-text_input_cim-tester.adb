-- ============================================================================
-- guiyom-widget-text_input_cim-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Text_Input_Cim.Tester is
  procedure set_focus_probe
    (self      : in out Context;
     probe     : Focus_Probe;
     user_data : System.Address) is
  begin
    self.focus_probe_for_test      := probe;
    self.focus_probe_data_for_test := user_data;
  end set_focus_probe;

  procedure close_admission_for_test (self : in out Context) is
  begin
    Guiyom.Widget.Text_Input_Cim.close_admission (self);
  end close_admission_for_test;
end Guiyom.Widget.Text_Input_Cim.Tester;
