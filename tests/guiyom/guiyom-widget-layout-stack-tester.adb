-- ============================================================================
-- guiyom-widget-layout-stack-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Layout.Stack.Tester is

  function active_child_is_for_test
    (self  : in out Object'class;
     child : Guiyom.Widget.Widget_Access) return Boolean
  is
    token  : Guiyom.Widget.Lock_Token;
    result : Boolean;
  begin
    self.acquire (token);
    begin
      result := self.active_child = child;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end active_child_is_for_test;

end Guiyom.Widget.Layout.Stack.Tester;
