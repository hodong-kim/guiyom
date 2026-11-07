-- ============================================================================
-- tests-popup_race.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Test.Reporter;

package Tests.Popup_Race is

  -- Validates concurrent popup visibility transitions and event routing
  -- under asynchronous execution interleavings.
  procedure run (reporter : in out Clair.Test.Reporter.Context);

end Tests.Popup_Race;
