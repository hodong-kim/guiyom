-- ============================================================================
-- guiyom-widget-button_base.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Events;

package Guiyom.Widget.Button_Base is

  type Object is abstract new Guiyom.Widget.Object with private;
  type Button_Base_Access is access all Object'class;

  procedure on_clicked (self : in out Object) is null;

  function is_hovered (self : in out Object) return Boolean;
  function is_pressed (self : in out Object) return Boolean;

  overriding procedure on_mouse_enter
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_mouse_leave
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean);

  overriding procedure on_button_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_button_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context);

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  overriding procedure on_key_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event);

  overriding procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Guiyom.Widget.Focus_Effects);

private

  type Object is abstract new Guiyom.Widget.Object with record
    hovered : Boolean := False;
    pressed : Boolean := False;
    pointer_pressed : Boolean := False;
    keyboard_pressed : Boolean := False;
  end record;

end Guiyom.Widget.Button_Base;
