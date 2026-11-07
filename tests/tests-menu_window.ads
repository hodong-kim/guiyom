with Clair.Test.Reporter;
package Tests.Menu_Window is
  procedure run_attachment_receipt_probe;
  procedure run_cleanup_quarantine_probe;
  procedure run_ordinary_precommit_probe;
  procedure run_hierarchy_duration_probe
    (reporter : in out Clair.Test.Reporter.Context);
  procedure run (reporter : in out Clair.Test.Reporter.Context);
end Tests.Menu_Window;
