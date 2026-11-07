-- ============================================================================
-- guiyom-menus-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package Guiyom.Menus.Tester is

  -- Deliberately violates the single-parent provenance invariant so Snapshot
  -- rollback can be exercised after earlier Action holds were acquired.
  procedure clear_parent_for_test
    (model : not null Menu_Model_Access);

end Guiyom.Menus.Tester;
