-- ============================================================================
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Ada.Containers;
with Guiyom.Protocol.Widget_Lifecycle;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Session_Internals;
with Guiyom.Widget.Button_Base;
with Guiyom.Widget.Label;
with Guiyom.Widget.Label.Presentation;
with Guiyom.Widget.Menu_Item_View.Planning;
with Guiyom.Widget.Window_Impl;

package body Guiyom.Widget.Menu_View.Compact_Back is
  use type Ada.Containers.Count_Type;
  use type Guiyom.Protocol.Widget_Lifecycle.State;
  use type Guiyom.Protocol.Window_Control.Control_Revision;
  use type Guiyom.Events.Mouse_Button_Kind;

  -- These holds exist only during one hook invocation, never across a press.
  type Authority is limited record
    window : Guiyom.Widget.Widget_Access := null;
    root, pane : Guiyom.Widget.Widget_Access := null;
    lease : Guiyom.Session_Internals.Window_Call_Lease;
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    settled : Boolean := False;
    control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
    publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0;
  end record;

  procedure unlock (value : in out Authority) is
  begin
    if value.locked then
      value.locked := False;
      Guiyom.Widget.release(value.token);
    end if;
  end unlock;

  procedure settle (value : in out Authority) is
    first : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
    root : constant Guiyom.Widget.Widget_Access := value.root;
    pane : constant Guiyom.Widget.Widget_Access := value.pane;
    procedure remember (error : Ada.Exceptions.Exception_Occurrence) is
    begin
      if not failed then
        Ada.Exceptions.Save_Occurrence(first, error);
        failed := True;
      end if;
    end remember;
  begin
    if value.settled then return; end if;
    value.settled := True;
    value.root := null;
    value.pane := null;
    begin unlock(value);
    exception when error : others => remember(error); end;
    if pane /= null then
      begin Guiyom.Widget.release_live(pane);
      exception when error : others => remember(error); end;
    end if;
    if root /= null then
      begin Guiyom.Widget.release_live(root);
      exception when error : others => remember(error); end;
    end if;
    begin Guiyom.Session.Widget_Bridge.release_window_call(value.lease);
    exception when error : others => remember(error); end;
    if failed then Ada.Exceptions.Reraise_Occurrence(first); end if;
  end settle;

  procedure raise_failure
    (primary, secondary : Ada.Exceptions.Exception_Occurrence;
     has_secondary : Boolean) with No_Return;
  procedure raise_failure
    (primary, secondary : Ada.Exceptions.Exception_Occurrence;
     has_secondary : Boolean)
  is
    raising : Boolean := False;
    function clipped (text : String; maximum : Positive) return String is
      (text(text'First .. text'First + Natural'Min(text'Length, maximum) - 1));
  begin
    if has_secondary then
      declare
        message : constant String :=
          clipped(Ada.Exceptions.Exception_Message(primary), 512) & ASCII.LF &
          "Secondary Back cleanup failure: " &
          clipped(Ada.Exceptions.Exception_Name(secondary), 128) & ": " &
          clipped(Ada.Exceptions.Exception_Message(secondary), 256);
      begin
        raising := True;
        Ada.Exceptions.Raise_Exception
          (Ada.Exceptions.Exception_Identity(primary), message);
      end;
    end if;
    raising := True;
    Ada.Exceptions.Reraise_Occurrence(primary);
  exception
    when others =>
      if raising then raise; end if;
      Ada.Exceptions.Reraise_Occurrence(primary);
  end raise_failure;

  procedure settle_failure
    (value : in out Authority; primary : Ada.Exceptions.Exception_Occurrence)
    with No_Return;
  procedure settle_failure
    (value : in out Authority; primary : Ada.Exceptions.Exception_Occurrence)
  is
    secondary : Ada.Exceptions.Exception_Occurrence;
    failed : Boolean := False;
  begin
    begin settle(value);
    exception when error : others =>
      Ada.Exceptions.Save_Occurrence(secondary, error);
      failed := True;
    end;
    raise_failure(primary, secondary, failed);
  end settle_failure;

  -- Exact current topology under the Window boundary. Never follows a saved
  -- pane address; that address is only compared after fresh ownership proof.
  function capture_locked
    (self : in out Object; value : in out Authority) return Boolean
  is
    self_ref : constant Guiyom.Widget.Widget_Access := self'Unchecked_Access;
    parent : constant Guiyom.Widget.Widget_Access := Guiyom.Widget.Object(self).parent;
  begin
    if value.token.target /= value.window or else
       Guiyom.Widget.Object(self).lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       parent = null or else
       (if parent.is_lock_boundary or else parent.cached_lock_target = null
        then parent else parent.cached_lock_target) /= value.token.target or else
       parent.all not in Guiyom.Widget.Menu_View.Object'Class or else
       parent.lifecycle_state /= Guiyom.Protocol.Widget_Lifecycle.Alive or else
       not self.is_enabled or else not self.is_visible
    then return False; end if;
    declare
      view : Guiyom.Widget.Menu_View.Object renames
        Guiyom.Widget.Menu_View.Object(parent.all);
    begin
      if not view.compact or else not view.compact_child or else
         view.back_chrome /= self_ref or else view.children.length /= 2 or else
         view.children(2) /= self_ref or else
         value.window.children.length /= 1 or else
         value.window.children.first_element.all not in
           Guiyom.Widget.Menu_View.Object'Class
      then return False; end if;
    end;
    if not Guiyom.Widget.retain_live_locked
      (value.window.children.first_element, value.token)
    then return False; end if;
    value.root := value.window.children.first_element;
    Guiyom.Widget.Window_Impl.capture_menu_scope
      (Guiyom.Widget.Window_Impl.from_widget(value.window), value.lease,
       value.root, value.pane, value.control, value.publication);
    return value.control /= 0 and then value.pane = parent and then
      value.pane /= value.root;
  end capture_locked;

  function receipt (value : Authority) return Press_Receipt is
    ((session => value.lease.owner, window => value.lease.identity,
      pane => value.pane.all'Address, control => value.control,
      publication => value.publication));

  function create (enabled : Boolean) return Guiyom.Widget.Widget_Access is
    self : Guiyom.Widget.Widget_Access := new Object;
    token : Guiyom.Widget.Lock_Token;
    locked : Boolean := False;
    label_node : Guiyom.Widget.Widget_Access;
  begin
    Guiyom.Widget.Menu_Item_View.Planning.initialize
      (Guiyom.Widget.Menu_Item_View.Object'Class(self.all), "<", enabled);
    self.set_focusable(False);
    self.set_enabled(enabled);
    self.acquire(token);
    locked := True;
    label_node := Guiyom.Widget.Menu_Item_View.Planning.owned_label_locked
      (Guiyom.Widget.Menu_Item_View.Object(self.all));
    locked := False;
    Guiyom.Widget.release(token);
    -- Exclusive unpublished ownership spans this numeric-demand opt-in.
    Guiyom.Widget.Label.Presentation.configure_numeric_evidence
      (Guiyom.Widget.Label.Object(label_node.all));
    return self;
  exception
    when error : others =>
      declare
        primary, secondary : Ada.Exceptions.Exception_Occurrence;
        failed : Boolean := False;
      begin
        Ada.Exceptions.Save_Occurrence(primary, error);
        if locked then
          locked := False;
          begin Guiyom.Widget.release(token);
          exception when cleanup : others =>
            Ada.Exceptions.Save_Occurrence(secondary, cleanup); failed := True;
          end;
        end if;
        begin
          -- This exclusive unpublished shell has only its unbound Label:
          -- no provider/layout, parent, admitted work or escaping live hold.
          -- Pending is therefore an invariant failure, not a retry protocol.
          Guiyom.Widget.destroy(self);
          if self /= null then
            raise Program_Error with "Back unpublished cleanup remained pending";
          end if;
        exception when cleanup : others =>
          if not failed then
            Ada.Exceptions.Save_Occurrence(secondary, cleanup); failed := True;
          end if;
        end;
        raise_failure(primary, secondary, failed);
      end;
  end create;

  overriding procedure on_button_press
    (self : in out Object; ev : access constant Guiyom.Events.Event;
     pointer_context : Guiyom.Widget.Pointer_Context)
  is
    value : Authority;
    window : constant Guiyom.Widget.Window.Handle :=
      Guiyom.Widget.Window.find_owning_window(self'Unchecked_Access);
  begin
    if Guiyom.Widget.Window.Presentation.try_acquire_window
      (window, value.window, value.lease)
    then
      Guiyom.Widget.acquire_pointer_context
        (self, pointer_context, value.token, value.locked);
      if value.locked then
        self.press := NO_PRESS;
        if ev.button.which = Guiyom.Events.Left and then
           capture_locked(self, value)
        then
          self.press := receipt(value);
        end if;
        unlock(value);
      end if;
    end if;
    -- The original dispatch context remains the only press authority.
    Guiyom.Widget.Button_Base.on_button_press
      (Guiyom.Widget.Button_Base.Object(self), ev, pointer_context);
    settle(value);
  exception
    when error : others => settle_failure(value, error);
  end on_button_press;

  overriding procedure on_input_retired_locked
    (self : in out Object; scope : Guiyom.Widget.Input_Retirement_Scope;
     repaint_needed : in out Boolean) is
  begin
    if scope in Guiyom.Widget.Pointer_Input | Guiyom.Widget.All_Input then
      self.press := NO_PRESS;
    end if;
    Guiyom.Widget.Button_Base.on_input_retired_locked
      (Guiyom.Widget.Button_Base.Object(self), scope, repaint_needed);
  end on_input_retired_locked;

  overriding procedure on_clicked (self : in out Object) is
    saved : Press_Receipt;
    value : Authority;
    window : Guiyom.Widget.Window.Handle;
    accepted : Boolean;
    pragma Unreferenced(accepted);
  begin
    self.acquire(value.token); value.locked := True;
    saved := self.press;
    self.press := NO_PRESS; -- One-shot before any reentrant retirement.
    unlock(value);
    if saved.control = 0 then settle(value); return; end if;
    window := Guiyom.Widget.Window.find_owning_window(self'Unchecked_Access);
    if Guiyom.Widget.Window.Presentation.try_acquire_window
      (window, value.window, value.lease)
    then
      Guiyom.Widget.try_acquire_on_boundary
        (self, value.window, value.token, value.locked);
      if value.locked then
        if capture_locked(self, value) and then receipt(value) = saved then
          unlock(value);
          accepted := Guiyom.Widget.Window_Impl.leave_menu_scope
            (Guiyom.Widget.Window_Impl.from_widget(value.window), value.lease,
             value.root, value.pane, saved.control, saved.publication);
        else
          unlock(value);
        end if;
      end if;
    end if;
    settle(value);
  exception
    when error : others => settle_failure(value, error);
  end on_clicked;
end Guiyom.Widget.Menu_View.Compact_Back;
