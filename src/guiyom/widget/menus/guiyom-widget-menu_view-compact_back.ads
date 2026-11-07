-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Events;
private with Guiyom.Widget.Menu_Item_View;
private with Guiyom.Widget.Window.Presentation;
private with Guiyom.Protocol.Window_Control;
private with System;

-- Internal compact-pane chrome, not a model entry or Action.
private package Guiyom.Widget.Menu_View.Compact_Back is
  function create (enabled : Boolean) return Guiyom.Widget.Widget_Access;
private
  type Press_Receipt is record
    session : System.Address := System.Null_Address;
    window : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    pane : System.Address := System.Null_Address;
    control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
  end record;
  NO_PRESS : constant Press_Receipt := (others => <>);
  type Object is new Guiyom.Widget.Menu_Item_View.Object with record
    press : Press_Receipt := NO_PRESS;
  end record;
  overriding procedure on_button_press
    (self : in out Object; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);
  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);
  overriding procedure on_clicked (self : in out Object);
end Guiyom.Widget.Menu_View.Compact_Back;
