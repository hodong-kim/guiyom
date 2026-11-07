-- ============================================================================
-- tests-causality.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Reporter;

package Tests.Causality is

  -----------------------------------------------------------------------------
  -- Executes causality and lifecycle ordering regression scenarios.
  -----------------------------------------------------------------------------
  procedure run (reporter : in out Clair.Test.Reporter.Context);

end Tests.Causality;
