-- ============================================================================
-- guiyom-widget-window-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Widget.Window_Impl;

package body Guiyom.Widget.Window.Tester is

  function initial_child_quarantine_matches_for_test
    (owner, child : not null Guiyom.Widget.Widget_Access) return Boolean is
  begin
    return Guiyom.Widget.Window_Impl.test_initial_child_quarantine_matches
      (Guiyom.Widget.Window_Impl.from_widget(owner), child);
  end initial_child_quarantine_matches_for_test;

  procedure acquire
    (self  : Handle;
     ref   : out Guiyom.Widget.Window_Impl.Ref;
     lease : out Guiyom.Session.Widget_Bridge.Window_Call_Lease)
  is
    object : Guiyom.Widget.Widget_Access;
  begin
    if self.is_null then
      raise Program_Error with "Window.Tester: null Handle";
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

  function implementation_for_call (call : Active_Call)
  return Guiyom.Widget.Window_Impl.Ref is
  begin
    if call.object = null then
      raise Program_Error with "Window.Tester: inactive call";
    end if;

    return Guiyom.Widget.Window_Impl.from_widget (call.object);
  end implementation_for_call;

  procedure acquire_call_for_test
    (self : Handle;
     call : out Active_Call) is
  begin
    if self.is_null then
      raise Program_Error with "Window.Tester: null Handle";
    end if;

    Guiyom.Session.Widget_Bridge.acquire_window_call
      (self.context.all, self.identity, call.object, call.lease);
  end acquire_call_for_test;

  procedure release_call_for_test (call : in out Active_Call) is
  begin
    Guiyom.Session.Widget_Bridge.release_window_call (call.lease);
    call.object := null;
  end release_call_for_test;

  function configure_strict_root_for_test
    (call : in out Active_Call; root : not null Guiyom.Widget.Widget_Access;
     extent : Guiyom.Size) return Boolean is
  begin
    return Guiyom.Widget.Window_Impl.configure_strict_root
      (implementation_for_call(call), call.lease, root, extent);
  end configure_strict_root_for_test;

  procedure set_theme_with_call_for_test
    (call       : in out Active_Call;
     definition : Guiyom.Theme.Definition)
  is
    ref : constant Guiyom.Widget.Window_Impl.Ref
        := implementation_for_call (call);
  begin
    Guiyom.Widget.Window_Impl.set_theme (ref, call.lease, definition);
  end set_theme_with_call_for_test;

  procedure capture_theme_with_call_for_test
    (call       : in out Active_Call;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision)
  is
    ref : constant Guiyom.Widget.Window_Impl.Ref
        := implementation_for_call (call);
  begin
    Guiyom.Widget.Window_Impl.test_capture_theme
      (ref, call.lease, definition, revision);
  end capture_theme_with_call_for_test;

  function lifecycle_state_with_call_for_test (call : in out Active_Call)
  return Guiyom.Protocol.Widget_Lifecycle.State
  is
    ref : constant Guiyom.Widget.Window_Impl.Ref
        := implementation_for_call (call);
  begin
    return Guiyom.Widget.Window_Impl.test_lifecycle_state (ref, call.lease);
  end lifecycle_state_with_call_for_test;

  function is_layout_pending_with_call_for_test (call : in out Active_Call)
  return Boolean
  is
    ref : constant Guiyom.Widget.Window_Impl.Ref
        := implementation_for_call (call);
  begin
    return Guiyom.Widget.Window_Impl.test_is_layout_pending (ref, call.lease);
  end is_layout_pending_with_call_for_test;

  function is_paint_pending_with_call_for_test (call : in out Active_Call)
  return Boolean
  is
    ref : constant Guiyom.Widget.Window_Impl.Ref
        := implementation_for_call (call);
  begin
    return Guiyom.Widget.Window_Impl.test_is_paint_pending (ref, call.lease);
  end is_paint_pending_with_call_for_test;

  function identity_for_test (self : Handle) return Guiyom.Window_Identity is
  begin
    return self.identity;
  end identity_for_test;

  function retain_widget_for_test (self : Handle)
  return Guiyom.Widget.Widget_Access
  is
    lease    : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    object   : Guiyom.Widget.Widget_Access := null;
    retained : Boolean := False;
  begin
    if self.is_null then
      raise Program_Error with "Window.Tester: null Handle";
    end if;

    Guiyom.Session.Widget_Bridge.acquire_window_call
      (self.context.all, self.identity, object, lease);
    retained := Guiyom.Widget.retain_live (object);

    if not retained then
      raise Program_Error with
        "Window.Tester: live Window could not be retained";
    end if;

    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return object;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      if retained then
        Guiyom.Widget.release_live (object);
      end if;
      raise;
  end retain_widget_for_test;

  procedure measure_for_test
    (self        : Handle;
     constraints : Guiyom.Measure_Constraints)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.measure (ref, lease, constraints);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end measure_for_test;

  procedure arrange_for_test
    (self           : Handle;
     allocated_rect : Guiyom.Rect)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.arrange (ref, lease, allocated_rect);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end arrange_for_test;

  function geometry_for_test (self : Handle) return Guiyom.Rect
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Guiyom.Rect;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.get_geometry (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end geometry_for_test;

  function measure_result_for_test (self : Handle) return Guiyom.Measure_Result
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Guiyom.Measure_Result;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.get_measure_result (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end measure_result_for_test;

  procedure capture_recovery_snapshot_for_test
    (self : Handle;
     item : out Guiyom.Snapshot.Window_Snapshot)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.capture_recovery_snapshot (ref, lease, item);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end capture_recovery_snapshot_for_test;

  procedure dispatch_event_for_test
    (self  : Handle;
     ev_id : Guiyom.Events.Event_Type;
     ev    : access constant Guiyom.Events.Event)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.dispatch_event_internal (ref, lease, ev_id, ev);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end dispatch_event_for_test;

  function is_realized (self : Handle) return Boolean
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Boolean;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_is_realized (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end is_realized;

  procedure set_realized_for_test
    (self  : Handle;
     state : Boolean)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_set_realized (ref, lease, state);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end set_realized_for_test;

  function is_layout_pending (self : Handle) return Boolean
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Boolean;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_is_layout_pending (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end is_layout_pending;

  function is_paint_pending (self : Handle) return Boolean
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Boolean;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_is_paint_pending (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end is_paint_pending;

  procedure arm_prepared_root_commit_failure_for_test (self : Handle)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_arm_prepared_root_commit_failure
      (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end arm_prepared_root_commit_failure_for_test;

  function prepared_layout_quarantined_for_test (self : Handle) return Boolean
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Boolean;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_prepared_layout_quarantined
      (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end prepared_layout_quarantined_for_test;

  procedure paint_stale_prepared_layout_for_test (self : Handle)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_paint_stale_prepared_layout (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end paint_stale_prepared_layout_for_test;

  procedure cache_label_batch_for_test (self : Handle)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_cache_label_batch (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end cache_label_batch_for_test;

  function cached_batch_command_count_for_test (self : Handle) return Natural
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    count : Natural;
  begin
    acquire (self, ref, lease);
    count := Guiyom.Widget.Window_Impl.test_cached_batch_command_count (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return count;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end cached_batch_command_count_for_test;

  procedure prepare_label_root_layout_for_test
    (self : Handle; prepared, deferred : out Boolean)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_prepare_label_root_layout
      (ref, lease, prepared, deferred);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end prepare_label_root_layout_for_test;

  procedure dispatch_visual_for_test (self : Handle)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_dispatch_visual (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end dispatch_visual_for_test;

  procedure begin_paint_attempt_for_test (self : Handle)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_begin_paint_attempt (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end begin_paint_attempt_for_test;

  function complete_submitted_paint_for_test (self : Handle) return Boolean
  is
    ref        : Guiyom.Widget.Window_Impl.Ref;
    lease      : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    reschedule : Boolean;
  begin
    acquire (self, ref, lease);
    reschedule :=
      Guiyom.Widget.Window_Impl.test_complete_submitted_paint (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return reschedule;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end complete_submitted_paint_for_test;

  procedure clear_pending_work_for_test (self : in out Handle)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_clear_pending_work (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end clear_pending_work_for_test;

  procedure resolve_pending_layout_for_test
    (self : Handle; size : Guiyom.Size)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_resolve_pending_layout (ref, lease, size);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end resolve_pending_layout_for_test;

  function has_native_size (self : Handle) return Boolean
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Boolean;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_has_native_size (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end has_native_size;

  procedure capture_render_target_for_test
    (self      : Handle;
     available : out Boolean;
     size      : out Guiyom.Physical_Size)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_capture_render_target
      (ref, lease, available, size);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end capture_render_target_for_test;

  procedure capture_surface_configuration_for_test
    (self          : Handle;
     configuration : out Guiyom.Protocol.Window_Control.Surface_Configuration)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_capture_surface_configuration
      (ref, lease, configuration);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end capture_surface_configuration_for_test;

  function popup_overlay_id_for_test (self : Handle) return Guiyom.Widget.Window.Presentation.Overlay_Id
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Guiyom.Widget.Window.Presentation.Overlay_Id;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_popup_overlay_id (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end popup_overlay_id_for_test;

  function popup_geometry_for_test (self : Handle) return Guiyom.Rect
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Guiyom.Rect;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_popup_geometry (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end popup_geometry_for_test;

  function popup_owner_for_test (self : Handle)
  return Guiyom.Widget.Widget_Access
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Guiyom.Widget.Widget_Access;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_popup_owner (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end popup_owner_for_test;

  function popup_chain_depth_for_test (self : Handle) return Natural
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Natural;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_popup_chain_depth (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end popup_chain_depth_for_test;

  function popup_overlay_id_at_depth_for_test
    (self  : Handle;
     depth : Positive) return Guiyom.Widget.Window.Presentation.Overlay_Id
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Guiyom.Widget.Window.Presentation.Overlay_Id;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_popup_overlay_id_at_depth
      (ref, lease, depth);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end popup_overlay_id_at_depth_for_test;

  function overlay_count_for_test (self : Handle) return Natural
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Natural;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_overlay_count (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end overlay_count_for_test;

  function active_overlay_count_for_test (self : Handle) return Natural
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Natural;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_active_overlay_count (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end active_overlay_count_for_test;

  function tooltip_active_for_test (self : Handle) return Boolean
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Boolean;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_tooltip_active (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others => Guiyom.Session.Widget_Bridge.release_window_call (lease); raise;
  end tooltip_active_for_test;

  function tooltip_pointer_trigger_for_test (self : Handle) return Boolean
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Boolean;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_tooltip_pointer_trigger (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others => Guiyom.Session.Widget_Bridge.release_window_call (lease); raise;
  end tooltip_pointer_trigger_for_test;

  function tooltip_source_address_for_test (self : Handle) return System.Address
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : System.Address;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_tooltip_source_address (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others => Guiyom.Session.Widget_Bridge.release_window_call (lease); raise;
  end tooltip_source_address_for_test;

  function tooltip_view_address_for_test (self : Handle) return System.Address
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : System.Address;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_tooltip_view_address (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others => Guiyom.Session.Widget_Bridge.release_window_call (lease); raise;
  end tooltip_view_address_for_test;

  function tooltip_text_for_test (self : Handle) return String
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    declare
      value : constant String :=
        Guiyom.Widget.Window_Impl.test_tooltip_text (ref, lease);
    begin
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      return value;
    end;
  exception
    when others => Guiyom.Session.Widget_Bridge.release_window_call (lease); raise;
  end tooltip_text_for_test;

  procedure capture_tooltip_geometry_for_test
    (self   : Handle;
     active : out Boolean;
     rect   : out Guiyom.Rect)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_capture_tooltip_geometry
      (ref, lease, active, rect);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others => Guiyom.Session.Widget_Bridge.release_window_call (lease); raise;
  end capture_tooltip_geometry_for_test;

  procedure reconcile_tooltip_for_test (self : Handle)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_reconcile_tooltip (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others => Guiyom.Session.Widget_Bridge.release_window_call (lease); raise;
  end reconcile_tooltip_for_test;

  procedure fail_next_tooltip_construction_for_test (self : Handle)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_fail_next_tooltip_construction (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others => Guiyom.Session.Widget_Bridge.release_window_call (lease); raise;
  end fail_next_tooltip_construction_for_test;

  procedure set_next_overlay_id_for_test
    (self  : Handle;
     value : Guiyom.Widget.Window.Presentation.Overlay_Id)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_set_next_overlay_id (ref, lease, value);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end set_next_overlay_id_for_test;

  function lifecycle_state_for_test (self : Handle)
  return Guiyom.Protocol.Widget_Lifecycle.State
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Guiyom.Protocol.Widget_Lifecycle.State;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_lifecycle_state (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end lifecycle_state_for_test;

  function control_revision_for_test (self : Handle)
  return Guiyom.Protocol.Window_Control.Control_Revision
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
    value : Guiyom.Protocol.Window_Control.Control_Revision;
  begin
    acquire (self, ref, lease);
    value := Guiyom.Widget.Window_Impl.test_control_revision (ref, lease);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
    return value;
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end control_revision_for_test;

  procedure capture_size_control_for_test
    (self     : Handle;
     snapshot : out Guiyom.Protocol.Window_Control.Size_Control_Snapshot)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_capture_size_control (ref, lease, snapshot);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end capture_size_control_for_test;

  procedure capture_theme_for_test
    (self       : Handle;
     definition : out Guiyom.Theme.Definition;
     revision   : out Guiyom.Theme.Revision)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_capture_theme
      (ref, lease, definition, revision);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end capture_theme_for_test;

  procedure set_theme_revision_for_test
    (self     : Handle;
     revision : Guiyom.Theme.Revision)
  is
    ref   : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.test_set_theme_revision (ref, lease, revision);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end set_theme_revision_for_test;


  function capture_visible_revision_for_test
    (call : in out Active_Call; root : Guiyom.Widget.Widget_Access)
    return Guiyom.Protocol.Window_Control.Control_Revision is
  begin
    return Guiyom.Widget.Window_Impl.capture_visible_revision
      (implementation_for_call (call), call.lease, root);
  end capture_visible_revision_for_test;

  procedure configure_ordinary_visibility_test
    (self : Handle; before_selection : Ordinary_Selection_Test_Hook := null;
     fail_show_allocation : Boolean := False;
     fail_hide_allocation : Boolean := False;
     compact_failures : access Natural := null)
  is
    ref : Guiyom.Widget.Window_Impl.Ref;
    lease : Guiyom.Session.Widget_Bridge.Window_Call_Lease;
  begin
    acquire (self, ref, lease);
    Guiyom.Widget.Window_Impl.configure_ordinary_visibility_test
      (ref, lease, Guiyom.Widget.Window_Impl.Ordinary_Selection_Test_Hook(before_selection),
       fail_show_allocation, fail_hide_allocation, compact_failures);
    Guiyom.Session.Widget_Bridge.release_window_call (lease);
  exception
    when others =>
      Guiyom.Session.Widget_Bridge.release_window_call (lease);
      raise;
  end configure_ordinary_visibility_test;

  function hide_at_revision_for_test
    (call : in out Active_Call;
     expected : Guiyom.Protocol.Window_Control.Control_Revision;
     root, focused : Guiyom.Widget.Widget_Access) return Boolean is
  begin
    return Guiyom.Widget.Window_Impl.hide_at_revision
      (implementation_for_call (call), call.lease, expected, root, focused);
  end hide_at_revision_for_test;

  procedure capture_menu_scope_for_test
    (call : in out Active_Call; root : Guiyom.Widget.Widget_Access;
     pane : out Guiyom.Widget.Widget_Access;
     control : out Guiyom.Protocol.Window_Control.Control_Revision;
     publication : out Guiyom.Widget.Window.Presentation.Popup_Publication_Revision) is
  begin
    Guiyom.Widget.Window_Impl.capture_menu_scope
      (implementation_for_call(call), call.lease, root, pane, control, publication);
  end capture_menu_scope_for_test;

  function menu_scope_is_current_locked_for_test
    (call : in out Active_Call; root, pane : Guiyom.Widget.Widget_Access;
     control : Guiyom.Protocol.Window_Control.Control_Revision;
     publication : Guiyom.Widget.Window.Presentation.Popup_Publication_Revision)
     return Boolean is
  begin
    return Guiyom.Widget.Window_Impl.menu_scope_is_current_locked
      (implementation_for_call(call), call.lease, root, pane, control, publication);
  end menu_scope_is_current_locked_for_test;

  function empty_menu_focus_locked_for_test
    (call : Active_Call; pane : not null Guiyom.Widget.Widget_Access;
     generation : out Interfaces.Unsigned_64) return Boolean
  is
    use type Interfaces.Unsigned_64;
    target : Guiyom.Widget.Widget_Access;
    valid : Boolean;
  begin
    if call.object = null then raise Program_Error with "Window.Tester: inactive call"; end if;
    valid := Guiyom.Widget.Window_Impl.observe_menu_focus_locked
      (call.object, pane, target, generation);
    return valid and then target = null and then generation /= 0;
  end empty_menu_focus_locked_for_test;

end Guiyom.Widget.Window.Tester;
