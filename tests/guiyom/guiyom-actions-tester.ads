-- ============================================================================
-- guiyom-actions-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package Guiyom.Actions.Tester is

  function reference_count_for_test
    (self : in out Action) return Natural;

end Guiyom.Actions.Tester;
