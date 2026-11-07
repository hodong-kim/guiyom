-- ============================================================================
-- guiyom-menus-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Menus.Tester is

  procedure clear_parent_for_test
    (model : not null Menu_Model_Access) is
  begin
    model.mutex.lock;
    model.parent := null;
    model.mutex.unlock;
  end clear_parent_for_test;

end Guiyom.Menus.Tester;
