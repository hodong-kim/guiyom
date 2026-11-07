-- tests-stress.ads
-- Copyright (c) 2026 Hodong Kim <nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY

with Clair.Test.Reporter;

package Tests.Stress is

  -- Validates architectural survivability under extreme contention,
  -- queue saturation, and event storms.
  procedure run (reporter : in out Clair.Test.Reporter.Context);

end Tests.Stress;
