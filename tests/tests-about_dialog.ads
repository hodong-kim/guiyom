-- ============================================================================
-- tests-about_dialog.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Reporter;

package Tests.About_Dialog is

  -- Explicit native backend probe, run only in an owned test display.
  procedure run_native_height_probe;

  procedure run (reporter : in out Clair.Test.Reporter.Context);

  -- Explicit, isolated FreeBSD xdg-open/BROWSER acceptance entry point.
  procedure run_launcher_probe
    (reporter : in out Clair.Test.Reporter.Context);

end Tests.About_Dialog;
