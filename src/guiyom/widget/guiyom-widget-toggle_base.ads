-- ============================================================================
-- guiyom-widget-toggle_base.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Button_Base;

package Guiyom.Widget.Toggle_Base is

  type Object is abstract new Guiyom.Widget.Button_Base.Object with private;
  type Toggle_Base_Access is access all Object'class;

  function is_checked (self : in out Object) return Boolean;
  procedure set_checked
    (self  : in out Object;
     state : Boolean);

  overriding procedure on_clicked (self : in out Object);

  procedure on_toggled (self : in out Object) is null;

private

  type Object is abstract new Guiyom.Widget.Button_Base.Object with record
    checked : Boolean := False;
  end record;

end Guiyom.Widget.Toggle_Base;
