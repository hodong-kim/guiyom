-- ============================================================================
-- guiyom-widget-button_base.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================

package body Guiyom.Widget.Button_Base is

  function is_hovered (self : in out Object) return Boolean
  is
    res : Boolean;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      res := self.hovered;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return res;
  end is_hovered;

  function is_pressed (self : in out Object) return Boolean
  is
    res : Boolean;
    token : Guiyom.Widget.Lock_Token;
  begin
    self.acquire (token);
    begin
      res := self.pressed;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    return res;
  end is_pressed;

  overriding procedure on_mouse_enter
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    pragma unreferenced (ev);
    changed : Boolean := False;
    token   : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      if not self.hovered then
        self.hovered := True;
        changed      := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.repaint;
    end if;
  end on_mouse_enter;

  overriding procedure on_mouse_leave
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    pragma unreferenced (ev);
    changed : Boolean := False;
    token   : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      if self.hovered or else self.pointer_pressed then
        self.hovered := False;
        self.pointer_pressed := False;
        self.pressed := self.keyboard_pressed;
        changed      := True;
      end if;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    if changed then
      self.repaint;
    end if;
  end on_mouse_leave;

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean)
  is
  begin
    if scope in Guiyom.Widget.Pointer_Input | Guiyom.Widget.All_Input then
      repaint_needed := repaint_needed or self.pointer_pressed;
      self.pointer_pressed := False;
    end if;
    if scope in Guiyom.Widget.Keyboard_Input | Guiyom.Widget.All_Input then
      repaint_needed := repaint_needed or self.keyboard_pressed;
      self.keyboard_pressed := False;
    end if;
    self.pressed := self.pointer_pressed or self.keyboard_pressed;
  end on_input_retired_locked;

  overriding procedure on_button_press
    (self            : in out Object;
     ev              : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current  : Boolean;
    focus_transition : Guiyom.Widget.Focus_Transition;
    locked           : Boolean := False;
    use type Guiyom.Events.Mouse_Button_Kind;
    token : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context
      (self, pointer_context, token, pointer_current);
    locked := pointer_current;
    if not pointer_current then return; end if;
    begin
      if ev.button.which = Guiyom.Events.Left and then self.is_focusable then
        Guiyom.Widget.request_widget_focus_locked
          (self, self'unchecked_access,
           transition => focus_transition,
           indicator_policy => Guiyom.Widget.Hide_Indicator);
      end if;
      locked := False;
      Guiyom.Widget.release (token);
      Guiyom.Widget.complete_focus_transition (focus_transition);
      Guiyom.Widget.acquire_pointer_context
        (self, pointer_context, token, pointer_current);
      locked := pointer_current;
      if not pointer_current then return; end if;
      pointer_current :=
        Guiyom.Widget.pointer_context_current_locked (self, pointer_context);
      if pointer_current then
        self.pointer_pressed := True;
        self.pressed         := True;
      end if;
    exception
      when others =>
        if locked then
          locked := False;
          Guiyom.Widget.release (token);
        end if;
        raise;
    end;
    if locked then
      locked := False;
      Guiyom.Widget.release (token);
    end if;

    if pointer_current then self.repaint; end if;
  exception
    when others =>
      if locked then
        locked := False;
        begin
          Guiyom.Widget.release (token);
        exception
          when others => null;
        end;
      end if;
      Guiyom.Widget.complete_focus_transition
        (focus_transition, suppress_failure => True);
      raise;
  end on_button_press;

  overriding procedure on_button_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    pointer_current : Boolean;
    pragma unreferenced (ev);
    was_pressed : Boolean;
    token       : Guiyom.Widget.Lock_Token;
  begin
    Guiyom.Widget.acquire_pointer_context (self, pointer_context, token, pointer_current);
      if not pointer_current then return; end if;
    begin
      was_pressed := self.pointer_pressed;
      self.pointer_pressed := False;
      self.pressed := self.keyboard_pressed;
    exception
      when others =>
        Guiyom.Widget.release (token);
        raise;
    end;
    Guiyom.Widget.release (token);

    self.repaint;

    if was_pressed then
      Guiyom.Widget.Button_Base.Object'class(self).on_clicked;
    end if;
  end on_button_release;

  overriding procedure on_key_press
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    token   : Guiyom.Widget.Lock_Token;
    changed : Boolean := False;
    transition : Guiyom.Widget.Focus_Transition;
  begin
    if Guiyom.Events.is_standard_key
         (ev.key, Guiyom.Events.Standard_Space) or else
       Guiyom.Events.is_standard_key
         (ev.key, Guiyom.Events.Standard_Enter)
    then
      self.acquire (token);
      begin
        Guiyom.Widget.request_widget_focus_locked
          (self, self'unchecked_access, transition, only_if_current => True);
        if not self.keyboard_pressed then
          self.keyboard_pressed := True;
          self.pressed := True;
          changed      := True;
        end if;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      if changed then
        self.repaint;
      end if;
      Guiyom.Widget.complete_focus_transition (transition);
    end if;
  exception
    when others =>
      Guiyom.Widget.complete_focus_transition
        (transition, suppress_failure => True);
      raise;
  end on_key_press;

  overriding procedure on_key_release
    (self : in out Object;
     ev   : access constant Guiyom.Events.Event)
  is
    was_pressed : Boolean := False;
    token       : Guiyom.Widget.Lock_Token;
  begin
    if Guiyom.Events.is_standard_key
         (ev.key, Guiyom.Events.Standard_Space) or else
       Guiyom.Events.is_standard_key
         (ev.key, Guiyom.Events.Standard_Enter)
    then
      self.acquire (token);
      begin
        was_pressed := self.keyboard_pressed;
        self.keyboard_pressed := False;
        self.pressed := self.pointer_pressed;
      exception
        when others =>
          Guiyom.Widget.release (token);
          raise;
      end;
      Guiyom.Widget.release (token);

      self.repaint;

      if was_pressed then
        Guiyom.Widget.Button_Base.Object'class(self).on_clicked;
      end if;
    end if;
  end on_key_release;

  overriding procedure commit_focus_state_locked
    (self    : in out Object;
     focused : Boolean;
     effects : in out Guiyom.Widget.Focus_Effects) is
  begin
    if not focused then
      effects.repaint := effects.repaint or self.keyboard_pressed;
      self.keyboard_pressed := False;
      self.pressed := self.pointer_pressed;
    end if;
  end commit_focus_state_locked;

end Guiyom.Widget.Button_Base;
