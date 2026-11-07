-- ============================================================================
-- guiyom-widget-menu_metrics_tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
package body Guiyom.Widget.Menu_Metrics_Tester is

  function direct_child_for_test
    (self  : in out Guiyom.Widget.Object'class;
     index : Positive) return Guiyom.Widget.Widget_Access
  is
    result : Guiyom.Widget.Widget_Access := null;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      if self.children.is_empty or else
         index not in self.children.first_index .. self.children.last_index
      then
        raise Constraint_Error with
          "Guiyom.Widget.Menu_Metrics_Tester: child index out of range";
      end if;

      result := self.children (index);
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return result;
  end direct_child_for_test;

end Guiyom.Widget.Menu_Metrics_Tester;
