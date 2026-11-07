with Clair.Test.Reporter;

package Tests.Default_UI_Density is
  procedure run (reporter : in out Clair.Test.Reporter.Context);
  procedure run_native_scroll_grid (reporter : in out Clair.Test.Reporter.Context);
  procedure run_prepared_root_commit_fault_probe
    (scroll_mode : Boolean;
     nested_mode : Boolean := False;
     sidebar_scroll_mode : Boolean := False;
     main_sidebar_mode : Boolean := False;
     navigation_mode : Boolean := False;
     framework_page : Boolean := False;
     basics_controls_page : Boolean := False;
     log_label_mode : Boolean := False;
     dual_scroll_mode : Boolean := False;
     selected_basics_log_mode : Boolean := False;
     hidden_basics_log_mode : Boolean := False;
     scroll_owner_count : Positive := 2) with No_Return;
  -- Explicit defect probe, outside canonical run until item-text policy is settled.
  procedure run_popup_content_probe
    (reporter : in out Clair.Test.Reporter.Context);
end Tests.Default_UI_Density;
