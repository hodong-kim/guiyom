-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
package Guiyom.Display.Wayland.Host_Tester is
  -- One fixture campaign owns identity issuance across all repetitions.
  procedure run_regular (iterations : Positive := 1);
  procedure run_unknown (removal : Boolean);
  procedure run_disposal_unknown (deferred : Boolean := False);
  procedure run_slot_scan;
  procedure run_content_detach_unknown;
  procedure run_scroll(iterations:Positive:=1);
  procedure run_control(iterations:Positive:=1);
  procedure run_output(iterations:Positive:=1);
  procedure run_busy(iterations:Positive:=1);
  procedure run_single_credit(slot:Natural;selected_queue:Boolean;cancel_pending:Boolean:=False);
  procedure run_burst(iterations:Positive:=1);
  procedure run_capacity(iterations:Positive:=1);
  procedure run_foreign(iterations:Positive:=1);
  procedure run_menus(iterations:Positive:=1);
  procedure run_qualification(iterations:Positive:=1);
  procedure run_qualification_menu(iterations:Positive:=1);
  procedure run_content(iterations:Positive:=1);
  procedure run_roles(iterations:Positive:=1);
  procedure run_role_shape_unknown(stage : Positive);
  procedure run_role_unknown(retirement:Boolean);
  procedure run_targets (iterations : Positive := 1);
  procedure run_target_unknown(stage : Positive);
  procedure run_target_return_unknown(throws : Boolean);
  procedure run_slot_unknown(deferred : Boolean);
end Guiyom.Display.Wayland.Host_Tester;
