-- ============================================================================
-- tests-label_presentation.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Reporter;

package Tests.Label_Presentation is

  procedure run (reporter : in out Clair.Test.Reporter.Context);

  -- Isolated phase snapshot probe; ownership failures terminate the child.
  -- Direct Box Candidate scope, count supplied by the isolated CLI.
  -- Isolated semantic/quarantine probe; not part of old-Box memory baseline.
  procedure run_box_storage_contract_probe (mode : String) with No_Return;

  procedure run_box_candidate_retained_probe
    (reporter : in out Clair.Test.Reporter.Context);

  procedure run_candidate_retained_probe
    (reporter : in out Clair.Test.Reporter.Context);

  procedure run_window_retained_probe
    (reporter : in out Clair.Test.Reporter.Context);

  -- Opt-in native resource/cost probe reusing the actual 256/257 root test.
  procedure run_window_capacity_probe
    (reporter : in out Clair.Test.Reporter.Context);


  -- Isolated process only: never unwinds ambiguous borrowed owners.
  procedure run_initial_about_quarantine_probe
    (consume_layout : Boolean; fail_prepare : Boolean) with No_Return;

  -- Isolated numeric-policy rejection plus uncertain native layout cleanup.
  procedure run_menu_numeric_quarantine_probe
    (consume_layout : Boolean) with No_Return;

  procedure run_initial_about_boundary_probe with No_Return;

  procedure run_nested_form_box_quarantine_probe
    (consume_layout : Boolean) with No_Return;
  procedure run_nested_box_quarantine_probe
    (consume_layout : Boolean; grid_mode : Boolean := False;
     frame_mode : Boolean := False; stack_mode : Boolean := False;
     split_mode : Boolean := False)
    with No_Return;

  -- Isolated process: an uncertain nested Grid release is not unwound.
  procedure run_direct_grid_quarantine_probe
    (consume_layout : Boolean) with No_Return;

  procedure run_menu_bar_quarantine_probe
    (consume_layout, nested : Boolean;
     main_area : Boolean := False) with No_Return;

  procedure run_scroll_layouts_quarantine_probe
    (consume_layout : Boolean) with No_Return;

  procedure run_scroll_quarantine_probe
    (window_owned, consume_layout : Boolean;
     titled : Boolean := False) with No_Return;

end Tests.Label_Presentation;
