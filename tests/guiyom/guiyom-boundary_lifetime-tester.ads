-- ============================================================================
-- guiyom-boundary_lifetime-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with System;

-- Test-source-only child. No production unit depends on this package.
package Guiyom.Boundary_Lifetime.Tester is
  procedure saturate_reclaim_holds
    (control : in out Guiyom.Boundary_Lifetime.Control;
     target : System.Address;
     generation : out Guiyom.Boundary_Lifetime.Generation);

  procedure restore_saturated_reclaim_holds
    (control : in out Guiyom.Boundary_Lifetime.Control;
     target : System.Address;
     generation : Guiyom.Boundary_Lifetime.Generation);
end Guiyom.Boundary_Lifetime.Tester;
