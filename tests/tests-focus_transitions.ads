-- ============================================================================
-- tests-focus_transitions.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Reporter;
package Tests.Focus_Transitions is
  procedure run_editor_cleanup_probe;
  procedure run_traversal_probe (mode : String);
  procedure run (reporter : in out Clair.Test.Reporter.Context);
end Tests.Focus_Transitions;
