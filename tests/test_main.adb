with Tests.Native_Creation;
with Tests.Native_Creation_Session;
with Ada.Text_IO;
-- ============================================================================
-- test_main.adb
-- Copyright (c) 2025,2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with run_standalone;
with Ada.Command_Line;
with Ada.Exceptions;
with Tests.Generated_Registry;
with Tests.About_Dialog;
with Tests.Border_Policy;
with Tests.Menu_Window;
with Tests.Label_Presentation;
with Tests.Default_UI_Density;
with Tests.Text_Editor;
with Tests.Thread_Stress;
with Tests.Session_Event_Source;
with Tests.Session;
with Tests.Command_Transfer_Failures;
with Tests.Display_Resource_Pool;
with Tests.Focus_Transitions;
with Clair.Test.Reporter;

procedure test_main
is
  procedure run_tests is
    reporter : Clair.Test.Reporter.Context;
  begin
    if Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--ordinary-precommit-probe"
    then
      Tests.Menu_Window.run_ordinary_precommit_probe;
    end if;
    if Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--startup-primary-unknown-probe"
    then
      Tests.Session.run_initial_startup_unknown_probe;
    end if;
    if Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--retire-only-storage-unknown-probe"
    then
      Tests.Session.run_retire_only_storage_unknown_probe;
    end if;
    if Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument(1) = "--menu-numeric-quarantine-probe"
    then
      if Ada.Command_Line.Argument(2) not in "retained" | "consumed" then
        raise Program_Error with "Invalid Menu numeric quarantine probe mode";
      end if;
      Tests.Label_Presentation.run_menu_numeric_quarantine_probe
        (consume_layout => Ada.Command_Line.Argument(2) = "consumed");
    end if;
    if Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument(1) = "--menu-attachment-receipt-probe"
    then
      Tests.Menu_Window.run_attachment_receipt_probe;
    end if;
    if Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument(1) = "--menu-cleanup-quarantine-probe"
    then
      Tests.Menu_Window.run_cleanup_quarantine_probe;
    end if;
    if Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument(1) = "--focus-editor-cleanup-probe"
    then
      Tests.Focus_Transitions.run_editor_cleanup_probe;
    end if;
    if Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument(1) = "--focus-traversal-probe"
    then
      Tests.Focus_Transitions.run_traversal_probe
        (Ada.Command_Line.Argument(2));
    end if;
    if Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument(1) = "--staging-quarantine-probe"
    then
      Tests.Text_Editor.run_staging_quarantine_probe
        (parked => Ada.Command_Line.Argument(2) = "parked",
         hidden_origin => Ada.Command_Line.Argument(2) = "origin",
         selection_emitter => Ada.Command_Line.Argument(2) in "selection-emitter" | "selection-work" | "selection-compound",
         admitted_work => Ada.Command_Line.Argument(2) = "selection-work",
         compound_failure => Ada.Command_Line.Argument(2) = "selection-compound");
    end if;
    if Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument(1) = "--composition-seed-probe"
    then
      Tests.Text_Editor.run_composition_seed_probe(Ada.Command_Line.Argument(2));
    end if;
    if Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument(1) = "--about-native-height-probe"
    then
      Tests.About_Dialog.run_native_height_probe;
      return;
    end if;
    if Ada.Command_Line.Argument_Count = 3 and then
       Ada.Command_Line.Argument(1) = "--about-quarantine-probe"
    then
      if Ada.Command_Line.Argument(2) not in "retained" | "consumed" or else
         Ada.Command_Line.Argument(3) not in "prepare" | "settle"
      then
        raise Program_Error with "Invalid About quarantine probe mode";
      end if;
      Tests.Label_Presentation.run_initial_about_quarantine_probe
        (consume_layout => Ada.Command_Line.Argument(2) = "consumed",
         fail_prepare => Ada.Command_Line.Argument(3) = "prepare");
    end if;
    if Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument(1) = "--dd08-box-storage-contract-probe"
    then
      Tests.Label_Presentation.run_box_storage_contract_probe
        (Ada.Command_Line.Argument(2));
    end if;
    if Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument(1) = "--dd08-root-commit-probe"
    then
      if Ada.Command_Line.Argument(2) not in
        "direct" | "scroll" | "nested" | "sidebar-scroll" |
        "main-sidebar-scroll" | "main-nav-scroll" |
        "main-nav-framework" | "main-nav-basics" |
        "main-nav-basics-log" | "main-nav-basics-log-hidden" | "basics-log" | "dual-scroll" | "seven-scroll"
      then
        raise Program_Error with "Invalid Window commit probe mode";
      end if;
      Tests.Default_UI_Density.run_prepared_root_commit_fault_probe
        (scroll_mode => Ada.Command_Line.Argument(2) in
           "scroll" | "sidebar-scroll" | "main-sidebar-scroll" |
           "main-nav-scroll" | "main-nav-framework" |
           "main-nav-basics" | "main-nav-basics-log" | "main-nav-basics-log-hidden" | "basics-log",
         nested_mode => Ada.Command_Line.Argument(2) = "nested",
         sidebar_scroll_mode =>
           Ada.Command_Line.Argument(2) in
             "sidebar-scroll" | "main-sidebar-scroll" |
             "main-nav-scroll" | "main-nav-framework" |
             "main-nav-basics" | "main-nav-basics-log" | "main-nav-basics-log-hidden" | "basics-log",
         main_sidebar_mode =>
           Ada.Command_Line.Argument(2) in
             "main-sidebar-scroll" | "main-nav-scroll" |
             "main-nav-framework" | "main-nav-basics" |
             "main-nav-basics-log" | "main-nav-basics-log-hidden",
         navigation_mode =>
           Ada.Command_Line.Argument(2) in
             "main-nav-scroll" | "main-nav-framework" |
           "main-nav-basics" | "main-nav-basics-log" | "main-nav-basics-log-hidden",
         framework_page =>
           Ada.Command_Line.Argument(2) = "main-nav-framework",
         basics_controls_page =>
           Ada.Command_Line.Argument(2) in
             "main-nav-basics" | "main-nav-basics-log" | "main-nav-basics-log-hidden",
         log_label_mode =>
           Ada.Command_Line.Argument(2) = "basics-log",
         dual_scroll_mode =>
           Ada.Command_Line.Argument(2) in "dual-scroll" | "seven-scroll",
         scroll_owner_count =>
           (if Ada.Command_Line.Argument(2) = "seven-scroll" then 7 else 2),
         selected_basics_log_mode =>
           Ada.Command_Line.Argument(2) in
             "main-nav-basics-log" | "main-nav-basics-log-hidden",
         hidden_basics_log_mode =>
           Ada.Command_Line.Argument(2) = "main-nav-basics-log-hidden");
    end if;
    if Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument(1) = "--dd08-nested-form-box-quarantine-probe"
    then
      if Ada.Command_Line.Argument(2) not in "retained" | "consumed" then
        raise Program_Error with "Invalid nested Form quarantine mode";
      end if;
      Tests.Label_Presentation.run_nested_form_box_quarantine_probe
        (consume_layout => Ada.Command_Line.Argument(2) = "consumed");
    end if;
    if Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument(1) in
         "--dd08-nested-box-quarantine-probe" |
         "--dd08-box-grid-quarantine-probe" |
         "--dd08-frame-box-quarantine-probe" |
         "--dd08-box-stack-quarantine-probe" |
         "--dd08-box-split-quarantine-probe"
    then
      if Ada.Command_Line.Argument(2) not in "retained" | "consumed" then
        raise Program_Error with "Invalid nested Box quarantine probe mode";
      end if;
      Tests.Label_Presentation.run_nested_box_quarantine_probe
        (consume_layout => Ada.Command_Line.Argument(2) = "consumed",
         grid_mode => Ada.Command_Line.Argument(1) =
           "--dd08-box-grid-quarantine-probe",
         frame_mode => Ada.Command_Line.Argument(1) =
           "--dd08-frame-box-quarantine-probe",
         stack_mode => Ada.Command_Line.Argument(1) =
           "--dd08-box-stack-quarantine-probe",
         split_mode => Ada.Command_Line.Argument(1) =
           "--dd08-box-split-quarantine-probe");
    end if;
    if Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument(1) = "--dd08-menu-bar-quarantine-probe"
    then
      if Ada.Command_Line.Argument(2) not in
        "retained" | "consumed" | "nested-retained" | "nested-consumed" |
        "main-retained" | "main-consumed"
      then
        raise Program_Error with "Invalid Menu_Bar quarantine mode";
      end if;
      Tests.Label_Presentation.run_menu_bar_quarantine_probe
        (consume_layout =>
           Ada.Command_Line.Argument(2) in
             "consumed" | "nested-consumed" | "main-consumed",
         nested =>
           Ada.Command_Line.Argument(2) in
             "nested-retained" | "nested-consumed" |
             "main-retained" | "main-consumed",
         main_area =>
           Ada.Command_Line.Argument(2) in
             "main-retained" | "main-consumed");
    end if;
    if Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument(1) = "--dd08-scroll-layouts-quarantine-probe"
    then
      if Ada.Command_Line.Argument(2) not in "retained" | "consumed" then
        raise Program_Error with "Invalid Scroll Layouts quarantine mode";
      end if;
      Tests.Label_Presentation.run_scroll_layouts_quarantine_probe
        (consume_layout => Ada.Command_Line.Argument(2) = "consumed");
    end if;
    if Ada.Command_Line.Argument_Count = 3 and then
       Ada.Command_Line.Argument(1) in
         "--dd08-scroll-quarantine-probe" |
         "--dd08-scroll-title-quarantine-probe"
    then
      if Ada.Command_Line.Argument(2) not in "candidate" | "window" or else
         Ada.Command_Line.Argument(3) not in "retained" | "consumed"
      then
        raise Program_Error with "Invalid Scroll quarantine probe mode";
      end if;
      Tests.Label_Presentation.run_scroll_quarantine_probe
        (window_owned => Ada.Command_Line.Argument(2) = "window",
         consume_layout => Ada.Command_Line.Argument(3) = "consumed",
         titled => Ada.Command_Line.Argument(1) =
           "--dd08-scroll-title-quarantine-probe");
    end if;
    if Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument(1) = "--dd08-grid-quarantine-probe"
    then
      if Ada.Command_Line.Argument(2) not in "retained" | "consumed" then
        raise Program_Error with "Invalid Grid quarantine probe mode";
      end if;
      Tests.Label_Presentation.run_direct_grid_quarantine_probe
        (consume_layout => Ada.Command_Line.Argument(2) = "consumed");
    end if;
    if Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument(1) = "--about-boundary-probe"
    then
      Tests.Label_Presentation.run_initial_about_boundary_probe;
    end if;
    Clair.Test.Reporter.configure_from_command_line (reporter);
    Clair.Test.Reporter.print_header (reporter);

    if Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--native-creation-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 2);
      Clair.Test.Reporter.run_suite
        (reporter, "Native_Creation", Tests.Native_Creation.run'access);
      Clair.Test.Reporter.run_suite
        (reporter, "Native_Creation_Session", Tests.Native_Creation_Session.run'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--ad11c-launcher-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "AD-11c native xdg-open launcher",
         Tests.About_Dialog.run_launcher_probe'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--thread-stress-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "Thread_Stress", Tests.Thread_Stress.run'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--session-event-source-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "Session_Event_Source", Tests.Session_Event_Source.run'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) =
         "--dd08-native-scroll-title-grid-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "DD-08 native exact titled Scroll",
         Tests.Default_UI_Density.run_native_scroll_grid'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--dd08-native-scroll-grid-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "DD-08 native exact Scroll",
         Tests.Default_UI_Density.run_native_scroll_grid'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--dd08-native-form-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "Default_UI_Density", Tests.Default_UI_Density.run'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--dd08-selection-retained-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "Default_UI_Density", Tests.Default_UI_Density.run'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--border-policy-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "Border_Policy", Tests.Border_Policy.run'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--prepared-label-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "Label_Presentation",
         Tests.Label_Presentation.run'access);
    elsif Ada.Command_Line.Argument_Count > 0 and then
       Ada.Command_Line.Argument (1) = "--dd08-box-candidate-retained-probe"
    then
      if Ada.Command_Line.Argument_Count not in 2 | 3 or else
        (Ada.Command_Line.Argument_Count = 3 and then
         Ada.Command_Line.Argument(3) not in "flow" | "form" | "form-sparse" | "menu-item" | "menu-view-items" | "menu-view-preview" | "menu-view-separators" | "expander-collapsed" | "expander-expanded")
      then
        raise Program_Error with "Invalid retained owner scope or argument count";
      end if;
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, (if Ada.Command_Line.Argument_Count = 2 then
          "DD-08 direct Box Candidate retained allocation"
          elsif Ada.Command_Line.Argument(3) = "flow" then
          "DD-08 direct Flow Candidate retained allocation"
          elsif Ada.Command_Line.Argument(3) = "menu-item" then
          "DD-08 direct Menu item Candidate retained allocation"
          elsif Ada.Command_Line.Argument(3) in "menu-view-items" | "menu-view-preview" | "menu-view-separators" then
          "DD-08 direct Menu View Candidate retained allocation"
          elsif Ada.Command_Line.Argument(3) in "expander-collapsed" | "expander-expanded" then
          "DD-08 direct ordinary Expander retained allocation"
          else "DD-08 direct Form Candidate retained allocation"),
         Tests.Label_Presentation.run_box_candidate_retained_probe'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--dd08-candidate-retained-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "DD-08 Candidate retained allocation",
         Tests.Label_Presentation.run_candidate_retained_probe'access);
    elsif Ada.Command_Line.Argument_Count = 2 and then
       Ada.Command_Line.Argument (1) = "--dd08-window-retained-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "DD-08 Window retained allocation",
         Tests.Label_Presentation.run_window_retained_probe'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--dd08-window-capacity-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "DD-08 Window root capacity",
         Tests.Label_Presentation.run_window_capacity_probe'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--about-height-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "About_Dialog", Tests.About_Dialog.run'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--menu-hierarchy-duration-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "Menu hierarchy declared duration",
         Tests.Menu_Window.run_hierarchy_duration_probe'Access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--menu-window-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "Menu_Window", Tests.Menu_Window.run'Access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--native-creation-repeat"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1000);
      for repetition in 1 .. 1000 loop
        Clair.Test.Reporter.run_suite
          (reporter, "Native Creation Session", Tests.Native_Creation_Session.run_repeat_case'access);
        exit when Clair.Test.Reporter.has_failures(reporter);
        Ada.Text_IO.Put_Line("PASS native-creation iteration");
      end loop;
      if not Clair.Test.Reporter.has_failures(reporter) then
        Ada.Text_IO.Put_Line("PASS native-creation repeat 1000");
      end if;
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--display-resource-transfer-repeat"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 100);
      for repetition in 1 .. 100 loop
        Clair.Test.Reporter.run_suite
          (reporter, "Deferred Resource Transfer", Tests.Display_Resource_Pool.run_transfer'access);
        if not Clair.Test.Reporter.has_failures(reporter) then
          Ada.Text_IO.Put_Line("PASS deferred-transfer iteration");
        end if;
      end loop;
      if not Clair.Test.Reporter.has_failures(reporter) then
        Ada.Text_IO.Put_Line("PASS deferred-transfer repeat 100");
      end if;
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--display-resource-pool-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "Display Resource Pool", Tests.Display_Resource_Pool.run'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--session-owner-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "Session", Tests.Session.run'access);
    elsif Ada.Command_Line.Argument_Count = 1 and then
       Ada.Command_Line.Argument (1) = "--command-transfer-probe"
    then
      Clair.Test.Reporter.set_suite_count (reporter, 1);
      Clair.Test.Reporter.run_suite
        (reporter, "Command Transfer Failures",
         Tests.Command_Transfer_Failures.run'access);
    else
      Tests.Generated_Registry.run_all (reporter);
    end if;

    Clair.Test.Reporter.print_summary (reporter);

    if Clair.Test.Reporter.has_failures (reporter) then
      Ada.Command_Line.set_exit_status (Ada.Command_Line.Failure);
    else
      Ada.Command_Line.set_exit_status (Ada.Command_Line.Success);
    end if;

  exception
    when e : others =>
      Clair.Test.Reporter.print_exception
        (reporter,
         Ada.Exceptions.exception_name (e),
         Ada.Exceptions.exception_message (e),
         Ada.Exceptions.exception_information (e));

      Ada.Command_Line.set_exit_status (Ada.Command_Line.Failure);

  end run_tests;
begin
  run_standalone (run_tests'access);
end test_main;
