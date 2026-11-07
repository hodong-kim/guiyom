-- ============================================================================
-- guiyom-systray-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;

package Guiyom.Systray.Tester is

  function dispatch_action_for_test
    (self   : in out Context;
     action : Positive) return Clair.Status.Code;

  function dispatch_activation_for_test
    (self : in out Context) return Clair.Status.Code;

  function current_menu_length_for_test
    (self : Context) return Natural;

end Guiyom.Systray.Tester;
