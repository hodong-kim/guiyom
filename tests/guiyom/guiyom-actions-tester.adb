-- ============================================================================
-- guiyom-actions-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package body Guiyom.Actions.Tester is

  function reference_count_for_test
    (self : in out Action) return Natural
  is
    result : Natural;
  begin
    self.mutex.lock;
    begin
      result := self.reference_count;
    exception
      when others =>
        self.mutex.unlock;
        raise;
    end;
    self.mutex.unlock;
    return result;
  end reference_count_for_test;

end Guiyom.Actions.Tester;
