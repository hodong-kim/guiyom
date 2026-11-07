-- ============================================================================
-- guiyom-wakeup-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Wakeup.Tester is

  -- Consumes one pending wakeup if present without blocking.
  procedure try_consume
    (self  : in out Context;
     found : out Boolean);

end Guiyom.Wakeup.Tester;
