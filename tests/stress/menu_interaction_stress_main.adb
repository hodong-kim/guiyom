-- ============================================================================
-- menu_interaction_stress_main.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Command_Line;
with Ada.Exceptions;
with Clair.Test.Reporter;
with Tests.Menu_Interaction_Stress;

procedure Menu_Interaction_Stress_Main is
  reporter : Clair.Test.Reporter.Context;
begin
  Clair.Test.Reporter.configure_from_command_line (reporter);
  Clair.Test.Reporter.print_header (reporter);
  Clair.Test.Reporter.set_suite_count (reporter, 1);

  Clair.Test.Reporter.run_suite
    (reporter,
     "Tests.Menu_Interaction_Stress",
     Tests.Menu_Interaction_Stress.run'access);

  Clair.Test.Reporter.print_summary (reporter);

  if Clair.Test.Reporter.has_failures (reporter) then
    Ada.Command_Line.set_exit_status (Ada.Command_Line.Failure);
  else
    Ada.Command_Line.set_exit_status (Ada.Command_Line.Success);
  end if;
exception
  when error : others =>
    Clair.Test.Reporter.print_exception
      (reporter,
       Ada.Exceptions.exception_name (error),
       Ada.Exceptions.exception_message (error),
       Ada.Exceptions.exception_information (error));
    Ada.Command_Line.set_exit_status (Ada.Command_Line.Failure);
end Menu_Interaction_Stress_Main;
