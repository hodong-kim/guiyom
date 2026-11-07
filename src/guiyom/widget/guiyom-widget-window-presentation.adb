-- ============================================================================
-- guiyom-widget-window-presentation.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Exceptions;
with Guiyom.Session.Widget_Bridge;
with Guiyom.Widget.Window_Impl;

package body Guiyom.Widget.Window.Presentation is

  use type Guiyom.Session.Context_Access;

  function try_acquire_window
    (self : Handle;
     object : out Guiyom.Widget.Widget_Access;
     lease : out Guiyom.Session_Internals.Window_Call_Lease) return Boolean is
  begin
    object := null;
    if self.is_null then return False; end if;
    return Guiyom.Session.Widget_Bridge.try_acquire_window_dispatch
      (self.context.all, self.identity, object, lease);
  end try_acquire_window;

  procedure append_selection_restage_locked
    (lease : in out Guiyom.Session_Internals.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     node : not null Selection_Restage_Node_Access;
     accepted : out Boolean) is
  begin
    Guiyom.Widget.Window_Impl.append_selection_restage_locked
      (Guiyom.Widget.Window_Impl.from_widget (lease.object),
       lease, boundary, node, accepted);
  end append_selection_restage_locked;

  procedure set_selection_restage_ready_locked
    (lease : in out Guiyom.Session_Internals.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     node : not null Selection_Restage_Node_Access;
     ready : Boolean) is
  begin
    Guiyom.Widget.Window_Impl.set_selection_restage_ready_locked
      (Guiyom.Widget.Window_Impl.from_widget (lease.object),
       lease, boundary, node, ready);
  end set_selection_restage_ready_locked;

  procedure emit_selection_staging_ready
    (node : not null Selection_Restage_Node_Access;
     boundary_settled : not null access Boolean)
  is
    use type Guiyom.Protocol.Window_Lifecycle.Cleanup_Progress_Notifier;
    session : Guiyom.Session.Context_Access;
    identity : Guiyom.Window_Identity;
    window, object : Guiyom.Widget.Widget_Access;
    lease : Guiyom.Session_Internals.Window_Call_Lease;
    token : Guiyom.Widget.Lock_Token;
    waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;
    detached, locked, acquired, lease_release_attempted : Boolean := False;
    failing : Boolean := False;
    fail_for_test : Boolean := False;
    admitted, requested : Boolean;

    procedure detach_locked is
    begin
      if not node.emitter_active or else node.state /= Queued then
        raise Program_Error with "Window: staging emitter lost its owned node";
      end if;
      waiter := node.emitter_waiter;
      node.emitter_waiter := Guiyom.Protocol.Window_Lifecycle.NO_CLEANUP_WAITER;
      node.emitter_failed := failing;
      node.emitter_active := False;
      detached := True;
    end detach_locked;

    procedure notify_cleanup is
      captured : constant Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter := waiter;
    begin
      waiter := Guiyom.Protocol.Window_Lifecycle.NO_CLEANUP_WAITER;
      if captured.notify /= null then
        captured.notify (captured.owner, captured.identity, captured.claim_id);
      end if;
    end notify_cleanup;

    procedure release_lease is
    begin
      if not lease_release_attempted then
        lease_release_attempted := True;
        Guiyom.Session.Widget_Bridge.release_window_call (lease);
      end if;
    end release_lease;

    procedure cleanup is
    begin
      -- Mark a failed handoff terminal before a fallible LCBS unwind can
      -- abandon it. Never retry an attempted, ambiguous boundary release.
      if not detached then
        if not locked then node.mutex.lock; locked := True; end if;
        detach_locked;
      end if;
      if locked then node.mutex.unlock; locked := False; end if;
      if acquired then
        acquired := False;
        Guiyom.Widget.release (token);
        boundary_settled.all := True;
      end if;
      if not boundary_settled.all then return; end if;
      -- No node/Editor access follows detach. A captured exact cleanup claim
      -- or dispatch lease owns the outside-lock notification/release tail.
      begin
        notify_cleanup;
      exception
        when others => release_lease; raise;
      end;
      release_lease;
    end cleanup;
  begin
    node.mutex.lock;
    locked := True;
    if not node.emitter_active or else node.state /= Queued or else
       node.session = null or else node.window = null
    then
      raise Program_Error with "Window: invalid staging emitter ownership";
    end if;
    session := node.session;
    identity := node.identity;
    window := node.window;
    fail_for_test := node.fail_emitter_for_test;
    node.fail_emitter_for_test := False;
    node.mutex.unlock;
    locked := False;

    if fail_for_test then
      raise Program_Error with "injected selection staging emitter failure";
    end if;
    admitted := Guiyom.Session.Widget_Bridge.try_acquire_window_dispatch
      (session.all, identity, object, lease);
    if admitted then
      if object /= window then
        raise Program_Error with "Window: staging emitter acquired different storage";
      end if;
      boundary_settled.all := False;
      object.acquire (token);
      acquired := True;
      node.mutex.lock;
      locked := True;
      set_selection_restage_ready_locked (lease, token, node, True);
      detach_locked;
      node.mutex.unlock;
      locked := False;
      acquired := False;
      Guiyom.Widget.release (token);
      boundary_settled.all := True;
      -- Publishing credit before making the node claimable loses a wake.
      requested := Guiyom.Session.Widget_Bridge.request_window_blocking_credit
        (session.all, identity);
      if not requested then
        raise Program_Error with "Window: staging readiness lost Session admission";
      end if;
    end if;
    cleanup;
  exception
    when failure : others =>
      failing := True;
      begin cleanup; exception when others => null; end;
      Ada.Exceptions.Reraise_Occurrence (failure);
  end emit_selection_staging_ready;

  function popup_publication_is_current_locked
    (lease    : in out Guiyom.Session_Internals.Window_Call_Lease;
     boundary : Guiyom.Widget.Boundary_Lease;
     popup    : not null Guiyom.Widget.Widget_Access;
     owner    : not null Guiyom.Widget.Widget_Access;
     id       : Overlay_Id;
     revision : Popup_Publication_Revision) return Boolean
  is
  begin
    return Guiyom.Widget.Window_Impl.popup_publication_is_current_locked
      (Guiyom.Widget.Window_Impl.from_widget (lease.object),
       lease, boundary, popup, owner, id, revision);
  end popup_publication_is_current_locked;

  procedure capture_root_popup_width_locked
    (lease       : in out Guiyom.Session_Internals.Window_Call_Lease;
     boundary    : Guiyom.Widget.Boundary_Lease;
     popup       : not null Guiyom.Widget.Widget_Access;
     owner       : not null Guiyom.Widget.Widget_Access;
     id          : Overlay_Id;
     revision    : Popup_Publication_Revision;
     constraints : out Guiyom.Axis_Constraints;
     current     : out Boolean)
  is
  begin
    Guiyom.Widget.Window_Impl.capture_root_popup_width_locked
      (Guiyom.Widget.Window_Impl.from_widget (lease.object),
       lease, boundary, popup, owner, id, revision, constraints, current);
  end capture_root_popup_width_locked;

  function capture_input_cleanup
    (self : Handle; revision : Popup_Publication_Revision)
    return Guiyom.Widget.Input_Retirement_Cleanup is
    ((session => self.context, window => self.identity,
      revision => Interfaces.Unsigned_64(revision)));

  function cleanup_window (cleanup : Guiyom.Widget.Input_Retirement_Cleanup)
    return Handle is
    ((context => Guiyom.Session.Context_Access(cleanup.session),
      identity => cleanup.window));

  procedure acquire
    (self  : Handle;
     ref   : out Guiyom.Widget.Window_Impl.Ref;
     lease : out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    object : Guiyom.Widget.Widget_Access;
  begin
    ref := Guiyom.Widget.Window_Impl.NULL_REF;
    if self.context = null or else
       self.identity = Guiyom.NULL_WINDOW_IDENTITY
    then
      raise Program_Error with
        "Guiyom.Widget.Window.Presentation: null Window Handle";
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

  procedure release
    (lease : in out Guiyom.Session.Widget_Bridge.Window_Call_Lease) is
  begin
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  end release;

  function add_overlay
    (self                   : in out Handle;
     widget                 : Guiyom.Widget.Widget_Access;
     x                      : Guiyom.Coord;
     y                      : Guiyom.Coord;
     owner                  : Guiyom.Widget.Widget_Access := null;
     close_on_outside_press : Boolean := False;
     consume_owner_press    : Boolean := True)
  return Overlay_Id
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    result : Overlay_Id;
  begin
    acquire (self, ref, lease);
    result := Guiyom.Widget.Window_Impl.add_overlay
      (ref, lease, widget, x, y, owner, close_on_outside_press,
       consume_owner_press);
    release (lease);
    return result;
  exception
    when others =>
      release (lease);
      raise;
  end add_overlay;

  procedure remove_overlay
    (self : in out Handle;
     id   : Overlay_Id)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.remove_overlay (ref, lease, id);
    release (lease);
  exception
    when others =>
      release (lease);
      raise;
  end remove_overlay;

  procedure show_popup
    (self                   : in out Handle;
     popup                  : Guiyom.Widget.Widget_Access;
     x                      : Guiyom.Coord;
     y                      : Guiyom.Coord;
     owner                  : Guiyom.Widget.Widget_Access := null;
     dismiss_on_owner_press : Boolean := True;
     trap_tab               : Boolean := False;
     restore_focus          : Boolean := False;
     focus_return_target    : Guiyom.Widget.Widget_Access := null;
     follow_owner_layout    : Boolean := False;
     after_layout           : Popup_After_Layout_Callback := null;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.show_popup
      (ref,
       lease,
       popup,
       x,
       y,
       owner,
       dismiss_on_owner_press,
       trap_tab,
       restore_focus,
       focus_return_target,
       follow_owner_layout,
       after_layout, expected_control, expected_publication);
    release (lease);
  exception
    when others =>
      release (lease);
      raise;
  end show_popup;

  procedure show_child_popup
    (self         : in out Handle;
     parent_popup : not null Guiyom.Widget.Widget_Access;
     popup        : not null Guiyom.Widget.Widget_Access;
     x            : Guiyom.Coord;
     y            : Guiyom.Coord;
     opening_row  : Guiyom.Widget.Widget_Access := null;
     expected_control : Guiyom.Protocol.Window_Control.Control_Revision := 0;
     expected_publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision := 0)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.show_child_popup
      (ref, lease, parent_popup, popup, x, y, opening_row, expected_control, expected_publication);
    release (lease);
  exception
    when others =>
      release (lease);
      raise;
  end show_child_popup;

  procedure retain_child_popup
    (self         : in out Handle;
     parent_popup : not null Guiyom.Widget.Widget_Access;
     popup        : out Guiyom.Widget.Widget_Access)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    popup := null;
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.retain_child_popup
      (ref, lease, parent_popup, popup);
    release (lease);
  exception
    when others =>
      release (lease);
      raise;
  end retain_child_popup;

  function popup_chain_depth_of
    (self  : in out Handle;
     popup : not null Guiyom.Widget.Widget_Access) return Natural
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    result : Natural;
  begin
    acquire (self, ref, lease);
    result := Guiyom.Widget.Window_Impl.popup_chain_depth_of
      (ref, lease, popup);
    release (lease);
    return result;
  exception
    when others =>
      release (lease);
      raise;
  end popup_chain_depth_of;

  procedure hide_child_popups
    (self         : in out Handle;
     parent_popup : not null Guiyom.Widget.Widget_Access)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.hide_child_popups
      (ref, lease, parent_popup);
    release (lease);
  exception
    when others =>
      release (lease);
      raise;
  end hide_child_popups;

  procedure advance_focus_within
    (self  : in out Handle;
     scope : not null Guiyom.Widget.Widget_Access;
     dir   : Guiyom.Widget.Focus.Direction)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.advance_focus_within
      (ref, lease, scope, dir);
    release (lease);
  exception
    when others =>
      release (lease);
      raise;
  end advance_focus_within;

  function focus_is_within
    (self  : in out Handle;
     scope : not null Guiyom.Widget.Widget_Access) return Boolean
  is
    ref    : Guiyom.Widget.Window_Impl.Ref;
    lease  : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    result : Boolean;
  begin
    acquire (self, ref, lease);
    result := Guiyom.Widget.Window_Impl.focus_is_within
      (ref, lease, scope);
    release (lease);
    return result;
  exception
    when others =>
      release (lease);
      raise;
  end focus_is_within;

  procedure hide_popup (self : in out Handle)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.hide_popup (ref, lease);
    release (lease);
  exception
    when others =>
      release (lease);
      raise;
  end hide_popup;

  function get_popup_publication_state
    (self  : in out Handle;
     owner : Guiyom.Widget.Widget_Access) return Popup_Publication_State
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    result : Popup_Publication_State;
  begin
    acquire (self, ref, lease);
    result := Guiyom.Widget.Window_Impl.get_popup_publication_state
      (ref, lease, owner);
    release (lease);
    return result;
  exception
    when others =>
      release (lease);
      raise;
  end get_popup_publication_state;

  procedure retain_popup_if_owned_by
    (self  : in out Handle;
     owner : Guiyom.Widget.Widget_Access;
     popup : out Guiyom.Widget.Widget_Access;
     state : out Popup_Publication_State)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    popup := null;
    state :=
      (revision => INITIAL_POPUP_PUBLICATION_REVISION,
       is_current_owner => False);

    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.retain_popup_if_owned_by
      (ref, lease, owner, popup, state);
    release (lease);
  exception
    when others =>
      release (lease);
      raise;
  end retain_popup_if_owned_by;

  procedure try_get_popup_publication_state
    (self      : in out Handle;
     owner     : Guiyom.Widget.Widget_Access;
     state     : out Popup_Publication_State;
     available : out Boolean)
  is
    object : Guiyom.Widget.Widget_Access := null;
    ref    : Guiyom.Widget.Window_Impl.Ref;
    lease  : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    state :=
      (revision => INITIAL_POPUP_PUBLICATION_REVISION,
       is_current_owner => False);
    available := False;

    if owner = null then
      raise Program_Error with
        "Guiyom.Widget.Window.Presentation: popup authority query requires an owner";
    elsif self.is_null then
      return;
    end if;

    if not Guiyom.Session.Widget_Bridge.try_acquire_window_dispatch
      (self.context.all, self.identity, object, lease)
    then
      return;
    end if;

    begin
      ref := Guiyom.Widget.Window_Impl.from_widget (object);
      state := Guiyom.Widget.Window_Impl.get_popup_publication_state
        (ref, lease, owner);
      available := True;
    exception
      when others =>
        Guiyom.Session.Widget_Bridge.release_window_call (lease);
        raise;
    end;
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  end try_get_popup_publication_state;

  procedure hide_popup_if_owned_by
    (self  : in out Handle;
     owner : Guiyom.Widget.Widget_Access)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.hide_popup_if_owned_by (ref, lease, owner);
    release (lease);
  exception
    when others =>
      release (lease);
      raise;
  end hide_popup_if_owned_by;

  procedure hide_popup_if_owned_by
    (self                 : in out Handle;
     owner                : Guiyom.Widget.Widget_Access;
     publication_revision : Popup_Publication_Revision)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.hide_popup_if_owned_by
      (ref, lease, owner, publication_revision);
    release (lease);
  exception
    when others =>
      release (lease);
      raise;
  end hide_popup_if_owned_by;

  procedure try_hide_popup_if_owned_by
    (self                 : in out Handle;
     owner                : Guiyom.Widget.Widget_Access;
     publication_revision : Popup_Publication_Revision)
  is
    object : Guiyom.Widget.Widget_Access := null;
    ref    : Guiyom.Widget.Window_Impl.Ref;
    lease  : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    if owner = null then
      raise Program_Error with
        "Guiyom.Widget.Window.Presentation: popup hide requires an owner";
    elsif publication_revision = INITIAL_POPUP_PUBLICATION_REVISION then
      raise Program_Error with
        "Guiyom.Widget.Window.Presentation: popup hide requires a publication revision";
    elsif self.is_null then
      return;
    end if;

    if not Guiyom.Session.Widget_Bridge.try_acquire_window_dispatch
      (self.context.all, self.identity, object, lease)
    then
      return;
    end if;

    begin
      ref := Guiyom.Widget.Window_Impl.from_widget (object);
      Guiyom.Widget.Window_Impl.hide_popup_if_owned_by
        (ref, lease, owner, publication_revision);
    exception
      when others =>
        Guiyom.Session.Widget_Bridge.release_window_call (lease);
        raise;
    end;
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  end try_hide_popup_if_owned_by;

end Guiyom.Widget.Window.Presentation;
