-- ============================================================================
-- guiyom-widget-window.adb
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Clair.Status;
with Guiyom.Session_Internals;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Widget.Window_Impl;

package body Guiyom.Widget.Window is
  use type Guiyom.Session.Context_Access;

  procedure acquire
    (self  : Handle;
     ref   : out Guiyom.Widget.Window_Impl.Ref;
     lease : out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    object : Guiyom.Widget.Widget_Access;
  begin
    if self.context = null or else
       self.identity = Guiyom.NULL_WINDOW_IDENTITY
    then
      raise Program_Error with "Guiyom.Widget.Window: null Window Handle";
    end if;

    Guiyom.Session.Widget_Bridge.acquire_window_call
      (self.context.all, self.identity, object, lease);

    begin
      ref := Guiyom.Widget.Window_Impl.from_widget (object);
    exception
      when others =>
        Guiyom.Session.Widget_Bridge.release_window_call (lease);
        raise;
    end;
  end acquire;

  procedure release (lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) is
  begin
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  end release;

  function is_null (self : Handle) return Boolean is
    (self.context = null or else self.identity = Guiyom.NULL_WINDOW_IDENTITY);

  function find_owning_window (widget : Guiyom.Widget.Widget_Access)
  return Handle
  is
    context  : Guiyom.Session.Context_Access;
    identity : Guiyom.Window_Identity;
  begin
    if Guiyom.Widget.Window_Impl.find_owning_window_identity
         (widget, context, identity)
    then
      return (context => context, identity => identity);
    end if;
    return NULL_HANDLE;
  end find_owning_window;

  function create_internal
    (context             : Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
     transient_for       : Handle'class := NULL_HANDLE;
     dismissal_policy    : Guiyom.Widget.Window.Dismissal_Policy := Destroy_On_Close;
     compose_initial : access procedure
       (owner : Guiyom.Widget.Widget_Access; size : in out Guiyom.Size) := null;
     preparation : access Guiyom.Display.Resource_Pool.Window_Preparation := null;
     require_fixed_size : Boolean := True)
  return Handle'Class
  is
    use type Guiyom.Session_Internals.Window_Call_Lease_State;
    target : Guiyom.Widget.Window_Impl.Ref;
    target_lease : aliased Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    target_held : Boolean := False;
    target_handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    result : Handle := NULL_HANDLE;

    procedure note_cleanup_failure is
    begin
      if context /= null then
        Guiyom.Session.Widget_Bridge.note_lifecycle_failure
          (context.all, Clair.Status.INTERNAL_ERROR);
      end if;
    exception
      when others => null; -- The original constructor failure remains primary.
    end note_cleanup_failure;
  begin
    if context = null then
      raise Program_Error with "Guiyom.Widget.Window: null Session";
    end if;
    if not transient_for.is_null then
      if transient_for.context /= context then
        raise Program_Error with "transient target belongs to another Session";
      end if;
      acquire (Handle(transient_for), target, target_lease);
      target_held := True;
      target_handle := Guiyom.Widget.Window_Impl.get_handle
        (target, target_lease);
    end if;
    result.context := context;
    result.identity := Guiyom.Widget.Window_Impl.create
      (context, initial_client_size, title, policy, target_handle, dismissal_policy, compose_initial,
       transient_authority =>
         (if compose_initial /= null and then target_held then target_lease'access else null),
       preparation => preparation, require_fixed_size => require_fixed_size);
    if target_held then
      target_held := False;
      release (target_lease);
      if target_lease.state /= Guiyom.Session_Internals.Lease_Released then
        raise Program_Error with "Transient target authority release is uncertain";
      end if;
    end if;
    return result;
  exception
    when failure : others =>
      declare
        primary : Ada.Exceptions.Exception_Occurrence;
      begin
        Ada.Exceptions.Save_Occurrence (primary, failure);
        if target_held then
          target_held := False;
          -- A fatal child-boundary outcome may have moved this exact lease
          -- into the Registry-owned child. Never re-enter release in that case.
          if target_lease.state /= Guiyom.Session_Internals.Lease_Released then
            begin release (target_lease);
            exception when others => note_cleanup_failure; end;
          end if;
        end if;
        if not result.is_null then
          if target_lease.state = Guiyom.Session_Internals.Lease_Released then
            begin destroy (result);
            exception when others => note_cleanup_failure; end;
          else
            -- The Registry keeps exact construction ownership; an uncertain
            -- target lease must not trigger another Registry admission.
            note_cleanup_failure;
          end if;
        end if;
        Ada.Exceptions.Reraise_Occurrence (primary);
      end;
  end create_internal;

  function create
    (context             : Guiyom.Session.Context_Access;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
     transient_for       : Handle'class := NULL_HANDLE;
     dismissal_policy    : Guiyom.Widget.Window.Dismissal_Policy := Destroy_On_Close)
  return Handle
  is
  begin
    return Handle(create_internal
      (context, initial_client_size, title, policy, transient_for, dismissal_policy));
  end create;

  procedure destroy (self : in out Handle) is
  begin
    if self.is_null then
      return;
    end if;
    Guiyom.Session.Widget_Bridge.retire_window (self.context.all, self.identity);
    self := NULL_HANDLE;
  end destroy;

  procedure request_close (self : in out Handle) is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    event : aliased Guiyom.Events.Event :=
      (kind => Guiyom.Events.Window_Close, others => <>);
  begin
    acquire (self, ref, lease);
    begin
      event.window_id := Guiyom.Widget.Window_Impl.get_handle (ref, lease);
      Guiyom.Widget.Window_Impl.dispatch_event_internal
        (ref, lease, Guiyom.Events.Window_Close, event'access);
    exception
      when failure : others =>
        declare primary : Ada.Exceptions.Exception_Occurrence; begin
          Ada.Exceptions.Save_Occurrence (primary, failure);
          begin release (lease); exception when others => null; end;
          Ada.Exceptions.Reraise_Occurrence (primary);
        end;
    end;
    release (lease);
  end request_close;

  procedure add_child
    (self  : in out Handle;
     child : Guiyom.Widget.Widget_Access)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.add_child (r, l, child);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end add_child;
  procedure remove_child
    (self  : in out Handle;
     child : Guiyom.Widget.Widget_Access)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.remove_child (r, l, child);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end remove_child;
  procedure add_listener
    (self      : in out Handle;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.add_listener (r, l, event, handler, user_data);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end add_listener;
  function add_listener
    (self      : in out Handle;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS)
  return Guiyom.Widget.Listener_Id
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Guiyom.Widget.Listener_Id;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.add_listener
      (r, l, event, handler, user_data);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end add_listener;
  function add_c_listener
    (self      : in out Handle;
     event     : Guiyom.Events.Event_Type;
     handler   : Guiyom.Widget.C_Event_Handler;
     user_data : System.Address := System.NULL_ADDRESS)
  return Guiyom.Widget.Listener_Id
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Guiyom.Widget.Listener_Id;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.add_c_listener
      (r, l, event, handler, user_data);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end add_c_listener;
  procedure remove_listener
    (self  : in out Handle;
     event : Guiyom.Events.Event_Type;
     id    : Guiyom.Widget.Listener_Id)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.remove_listener (r, l, event, id);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end remove_listener;

  function request_client_size
    (self : in out Handle;
     size : Guiyom.Size) return Boolean
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    accepted : Boolean;
  begin
    acquire (self, r, l);
    accepted := Guiyom.Widget.Window_Impl.request_client_size (r, l, size);
    release (l);
    return accepted;
  exception
    when others =>
      release (l);
      raise;
  end request_client_size;
  function request_position
    (self : in out Handle;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord) return Boolean
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    accepted : Boolean;
  begin
    acquire (self, r, l);
    accepted := Guiyom.Widget.Window_Impl.request_position (r, l, x, y);
    release (l);
    return accepted;
  exception
    when others =>
      release (l);
      raise;
  end request_position;
  function request_anchor
    (self : in out Handle; anchor : Guiyom.Desktop_Anchor) return Boolean
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    accepted : Boolean;
  begin
    acquire (self, r, l);
    accepted := Guiyom.Widget.Window_Impl.request_anchor (r, l, anchor);
    release (l);
    return accepted;
  exception
    when others =>
      release (l);
      raise;
  end request_anchor;

  procedure invalidate_anchor (self : in out Handle) is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.invalidate_anchor (r, l);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end invalidate_anchor;

  function set_size_limits
    (self   : in out Handle;
     limits : Guiyom.Client_Size_Limits) return Boolean
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    accepted : Boolean;
  begin
    acquire (self, r, l);
    accepted := Guiyom.Widget.Window_Impl.set_size_limits (r, l, limits);
    release (l);
    return accepted;
  exception
    when others =>
      release (l);
      raise;
  end set_size_limits;
  function get_size_limits (self : in out Handle)
  return Guiyom.Client_Size_Limits
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Guiyom.Client_Size_Limits;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.get_size_limits (r, l);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end get_size_limits;
  function clear_size_limits (self : in out Handle) return Boolean
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    accepted : Boolean;
  begin
    acquire (self, r, l);
    accepted := Guiyom.Widget.Window_Impl.clear_size_limits (r, l);
    release (l);
    return accepted;
  exception
    when others =>
      release (l);
      raise;
  end clear_size_limits;
  function set_resizable
    (self      : in out Handle;
     resizable : Boolean) return Boolean
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    accepted : Boolean;
  begin
    acquire (self, r, l);
    accepted := Guiyom.Widget.Window_Impl.set_resizable (r, l, resizable);
    release (l);
    return accepted;
  exception
    when others =>
      release (l);
      raise;
  end set_resizable;
  function is_resizable (self : in out Handle) return Boolean
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Boolean;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.is_resizable (r, l);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end is_resizable;
  function get_observed_client_size (self : in out Handle)
    return Guiyom.Optional_Client_Size
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Guiyom.Optional_Client_Size;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.get_observed_client_size (r, l);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end get_observed_client_size;
  procedure set_size_policy
    (self   : in out Handle;
     policy : Guiyom.Size_Policy)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.set_size_policy (r, l, policy);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end set_size_policy;
  function get_size_policy (self : in out Handle) return Guiyom.Size_Policy
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Guiyom.Size_Policy;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.get_size_policy (r, l);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end get_size_policy;
  procedure clear_size_policy (self : in out Handle)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.clear_size_policy (r, l);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end clear_size_policy;
  procedure set_theme
    (self       : in out Handle;
     definition : Guiyom.Theme.Definition)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.set_theme (r, l, definition);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end set_theme;
  procedure set_visible
    (self  : in out Handle;
     state : Boolean)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.set_visible (r, l, state);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end set_visible;
  function is_visible (self : in out Handle) return Boolean
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Boolean;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.is_visible (r, l);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end is_visible;
  procedure set_modal
    (self : in out Handle; state : Boolean := True)
  is
    use type Guiyom.Session_Internals.Window_Call_Lease_State;
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    begin
      Guiyom.Widget.Window_Impl.set_modal (r, l, state);
    exception
      when failure : others =>
        declare
          primary : Ada.Exceptions.Exception_Occurrence;
        begin
          Ada.Exceptions.Save_Occurrence(primary, failure);
          begin release(l); exception when others => null; end;
          Ada.Exceptions.Reraise_Occurrence(primary);
        end;
    end;
    release(l);
    if l.state /= Guiyom.Session_Internals.Lease_Released then
      raise Program_Error with "Window modality authority release is uncertain";
    end if;
  end set_modal;
  function is_modal (self : in out Handle) return Boolean
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Boolean;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.is_modal (r, l);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end is_modal;
  function get_title (self : in out Handle)
  return Ada.Strings.Unbounded.Unbounded_String
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Ada.Strings.Unbounded.Unbounded_String;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.get_title (r, l);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end get_title;
  function get_transient_for_handle (self : in out Handle) return Guiyom.Window_Handle
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Guiyom.Window_Handle;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.get_transient_for_handle (r, l);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end get_transient_for_handle;
  function get_session (self : Handle)
  return Guiyom.Session.Context_Access is (self.context);
  procedure set_activation_mode
    (self : in out Handle;
     mode : Guiyom.Activation_Mode)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.set_activation_mode (r, l, mode);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end set_activation_mode;
  function get_activation_mode (self : in out Handle)
  return Guiyom.Activation_Mode
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Guiyom.Activation_Mode;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.get_activation_mode (r, l);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end get_activation_mode;
  function request_active_focus
    (self      : in out Handle;
     timestamp : Long_Long_Integer := 0) return Boolean
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    accepted : Boolean;
  begin
    acquire (self, r, l);
    accepted := Guiyom.Widget.Window_Impl.request_active_focus (r, l, timestamp);
    release (l);
    return accepted;
  exception
    when others =>
      release (l);
      raise;
  end request_active_focus;
  procedure request_widget_focus
    (self           : in out Handle;
     target         : Guiyom.Widget.Widget_Access;
     show_indicator : Boolean := True)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.request_widget_focus
      (r, l, target, show_indicator);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end request_widget_focus;
  procedure repaint (self : in out Handle)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.repaint (r, l);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end repaint;
  procedure invalidate
    (self       : in out Handle;
     dirty_area : Guiyom.Rect)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.invalidate (r, l, dirty_area);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end invalidate;
  procedure invalidate_layout (self : in out Handle)
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, r, l);
    Guiyom.Widget.Window_Impl.invalidate_layout (r, l);
    release (l);
  exception
    when others =>
      release (l);
      raise;
  end invalidate_layout;
  function get_handle (self : in out Handle) return Guiyom.Window_Handle
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Guiyom.Window_Handle;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.get_handle (r, l);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end get_handle;
  function get_scales (self : in out Handle) return Guiyom.Scale_Set
  is
    r : Guiyom.Widget.Window_Impl.Ref;
    l : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    v : Guiyom.Scale_Set;
  begin
    acquire (self, r, l);
    v := Guiyom.Widget.Window_Impl.get_scales (r, l);
    release (l);
    return v;
  exception
    when others =>
      release (l);
      raise;
  end get_scales;
end Guiyom.Widget.Window;
