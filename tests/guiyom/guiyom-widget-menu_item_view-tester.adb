-- ============================================================================
-- guiyom-widget-menu_item_view-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with Ada.Task_Identification;
package body Guiyom.Widget.Menu_Item_View.Tester is

  function observe_activation_locked
    (self : Object'Class) return Activation_Observation
  is
    use type Ada.Task_Identification.Task_Id;
    boundary : constant Guiyom.Widget.Widget_Access := Guiyom.Widget.Object(self).cached_lock_target;
  begin
    if Guiyom.Widget.Object(self).is_lock_boundary or else boundary = null or else
       boundary.lock_owner /= Ada.Task_Identification.Current_Task or else
       boundary.lock_count = 0
    then
      raise Program_Error with "Menu item observation requires exact row LCBS";
    end if;
    return (activation_enabled => self.activation_enabled,
            callback_present => self.activation_callback /= null,
            data => self.activation_data);
  end observe_activation_locked;

  function is_open_for_test (self : in out Object'class) return Boolean
  is
    result : Boolean;
    token  : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      result := self.open_state;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);
    return result;
  end is_open_for_test;

end Guiyom.Widget.Menu_Item_View.Tester;
