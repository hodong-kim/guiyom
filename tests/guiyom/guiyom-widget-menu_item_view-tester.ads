-- ============================================================================
-- guiyom-widget-menu_item_view-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

with System;
package Guiyom.Widget.Menu_Item_View.Tester is

  type Activation_Observation is record
    activation_enabled : Boolean := False;
    callback_present : Boolean := False;
    data : System.Address := System.Null_Address;
  end record;

  -- Exact row LCBS already held by this task. Copies only the actual semantic
  -- binding; no callback, acquisition, retain or handler pointer escapes.
  function observe_activation_locked
    (self : Object'Class) return Activation_Observation;

  function is_open_for_test (self : in out Object'class) return Boolean;

end Guiyom.Widget.Menu_Item_View.Tester;
