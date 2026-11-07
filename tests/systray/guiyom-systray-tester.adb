-- ============================================================================
-- guiyom-systray-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.System_Tray;

package body Guiyom.Systray.Tester is

  function dispatch_action_for_test
    (self   : in out Context;
     action : Positive) return Clair.Status.Code is
  begin
    return dispatch_action
      (self, Clair.System_Tray.Action_Id(action));
  end dispatch_action_for_test;

  function dispatch_activation_for_test
    (self : in out Context) return Clair.Status.Code is
  begin
    return dispatch_activation (self);
  end dispatch_activation_for_test;

  function current_menu_length_for_test
    (self : Context) return Natural is
  begin
    return Guiyom.Menus.Snapshots.length (self.current_menu);
  end current_menu_length_for_test;

end Guiyom.Systray.Tester;
