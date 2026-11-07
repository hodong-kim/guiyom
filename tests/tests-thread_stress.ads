-- guiyom/tests/tests-thread_stress.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY

with Clair.Test.Reporter;

package Tests.Thread_Stress is

  -- Validates the thread-agnostic architecture of the toolkit by simulating
  -- 1,000 concurrent background workers aggressively mutating a single UI
  -- component, ensuring absolute immunity to data races and deadlocks.
  procedure run (reporter : in out Clair.Test.Reporter.Context);

end Tests.Thread_Stress;
