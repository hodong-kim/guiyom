-- ============================================================================
-- tests-session.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Reporter;

package Tests.Session is

  -- Isolated process only; terminal ownership containment exits with code 86.
  procedure run_retire_only_storage_unknown_probe;
  procedure run_initial_startup_unknown_probe;

  procedure run (reporter : in out Clair.Test.Reporter.Context);

end Tests.Session;
