-- ============================================================================
-- guiyom-display-wayland-tester.adb
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Unchecked_Conversion;
with Ada.Unchecked_Deallocation;
with Guiyom.Protocol.Event_Staging;
with Interfaces.C.Strings;
with System;

with Guiyom.Display.Window_Control_Race_Tester;
package body Guiyom.Display.Wayland.Tester is

  use type Clair.Status.Code;

  procedure exercise_transient_mapping_for_test
    (first_map, stable_frame, remap, failure_preserved : out Boolean)
  is
    backend : Guiyom.Display.Window_Control_Race_Tester.Context;
    surface : Surface_Context;
    parent, child : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    lease : Guiyom.Display.Resource_Lease;
    held : Boolean := False;
    failed : Boolean := False;
    cleanup_started : Boolean := False;
    procedure cleanup is
    begin
      cleanup_started := True;
      if held then held := False; Guiyom.Display.release(lease); end if;
      backend.invalidate_handle(child);
      backend.confirm_destruction(child, Guiyom.Window_Control.Control_Revision'Last);
      backend.invalidate_handle(parent);
      backend.confirm_destruction(parent, Guiyom.Window_Control.Control_Revision'Last);
      backend.reap_orphaned_windows;
      backend.cleanup_deferred_resources;
      backend.purge_deferred_resources;
    end cleanup;
  begin
    backend.prepare_resource(parent, System'to_address(16#7100#));
    backend.prepare_resource(child, System'to_address(16#7300#));
    backend.prepare_transient_for(child, parent);
    backend.acquire_resource_lease(parent, lease);
    held := True;
    complete_content_mapping(backend, surface, lease);
    first_map := surface.content_mapped and then backend.transient_install_count = 2;
    complete_content_mapping(backend, surface, lease);
    stable_frame := backend.transient_install_count = 2;
    complete_unmap(surface);
    complete_content_mapping(backend, surface, lease);
    remap := surface.content_mapped and then backend.transient_install_count = 3;
    complete_unmap(surface);
    backend.fail_next_transient_install;
    begin complete_content_mapping(backend, surface, lease);
    exception when Program_Error => failed := True; end;
    failure_preserved := failed and then not surface.content_mapped and then
      backend.possible_transient_parent(child) = System'to_address(16#7100#);
    cleanup;
  exception
    when others =>
      if not cleanup_started then
        begin cleanup; exception when others => null; end;
      end if;
      raise;
  end exercise_transient_mapping_for_test;


  use type Interfaces.C.int;
  use type Interfaces.C.unsigned;
  use type Guiyom.Raster_Allocation_Byte_Count;

  function to_context_address is new Ada.Unchecked_Conversion
    (Context_Access, System.Address);
  function to_surface_address is new Ada.Unchecked_Conversion
    (Surface_Context_Access, System.Address);
  procedure free_surface is new Ada.Unchecked_Deallocation
    (Surface_Context, Surface_Context_Access);

  function set_raster_cache_reservation_for_test
    (self    : in out Context;
     fixture : in out Raster_Cache_Reservation_Fixture;
     amount  : Guiyom.Raster_Allocation_Byte_Count) return Boolean is
  begin
    return try_set_shm_cache_reservation (self, amount, fixture.token);
  end set_raster_cache_reservation_for_test;

  procedure release_raster_cache_for_test
    (fixture : in out Raster_Cache_Reservation_Fixture) is
  begin
    if Guiyom.Raster_Allocation.is_active (fixture.token) then
      Guiyom.Raster_Allocation.release (fixture.token);
    end if;
  end release_raster_cache_for_test;

  function raster_cache_reserved_bytes_for_test
    (fixture : Raster_Cache_Reservation_Fixture)
     return Guiyom.Raster_Allocation_Byte_Count is
  begin
    return Guiyom.Raster_Allocation.reserved_bytes (fixture.token);
  end raster_cache_reserved_bytes_for_test;

  procedure exercise_uncertain_shm_cleanup_for_test
    (self           : in out Context;
     amount         : Guiyom.Raster_Allocation_Byte_Count;
     cleanup_failed : out Boolean;
     retained_bytes : out Guiyom.Raster_Allocation_Byte_Count)
  is
    surface : Surface_Context_Access := new Surface_Context;
    slot    : constant Guiyom.Frame_Index := surface.cache'first;

    procedure cleanup_fixture is
    begin
      if surface /= null then
        if Guiyom.Raster_Allocation.is_active (surface.raster_reservation) then
          Guiyom.Raster_Allocation.release (surface.raster_reservation);
        end if;
        free_surface (surface);
      end if;
    end cleanup_fixture;
  begin
    cleanup_failed := False;
    retained_bytes := 0;

    if amount = 0 or else
       amount > Guiyom.Raster_Allocation_Byte_Count(Interfaces.C.int'last)
    then
      raise Program_Error with
        "invalid synthetic Wayland SHM cleanup byte count";
    end if;

    if not try_set_shm_cache_reservation
      (self, amount, surface.raster_reservation)
    then
      raise Program_Error with
        "synthetic Wayland SHM reservation was rejected";
    end if;

    surface.cache(slot).size := Interfaces.C.int(amount);
    surface.cache(slot).cleanup_uncertain := True;
    surface.cache(slot).cleanup_failure_status := Clair.Status.INTERNAL_ERROR;

    begin
      destroy_native_window
        (self,
         native_handle  => System.NULL_ADDRESS,
         device_context => to_surface_address (surface));

      -- Successful destruction frees Surface_Context. It is a test failure,
      -- but clear the borrowed pointer so the cleanup path cannot double-free.
      surface := null;
    exception
      when Program_Error =>
        cleanup_failed := True;
    end;

    if cleanup_failed and then surface /= null and then
       Guiyom.Raster_Allocation.is_active (surface.raster_reservation)
    then
      retained_bytes :=
        Guiyom.Raster_Allocation.reserved_bytes (surface.raster_reservation);
    end if;

    cleanup_fixture;
  exception
    when others =>
      cleanup_fixture;
      raise;
  end exercise_uncertain_shm_cleanup_for_test;

  procedure inject_native_event
    (self  : in out Context;
     event : Guiyom.Events.Event) is
  begin
    ingest_native_event (self'unchecked_access, event);
  end inject_native_event;

  procedure drain_native_events (self : in out Context) is
  begin
    drain_native_staging (self'unchecked_access);
  end drain_native_events;

  procedure c_toplevel_close_for_test
    (ctx_ptr : System.Address;
     handle  : Interfaces.Unsigned_64)
  with import, convention => c,
       external_name => "guiyom_wayland_on_toplevel_close";

  procedure inject_toplevel_close_for_test
    (self   : in out Context;
     handle : Guiyom.Window_Handle) is
  begin
    c_toplevel_close_for_test
      (to_context_address (self'unchecked_access),
       Interfaces.Unsigned_64(handle));
  end inject_toplevel_close_for_test;

  procedure process_control_commands_for_test
    (self         : in out Context;
     processed    : out Natural;
     rearm_posted : out Boolean) is
  begin
    process_control_queue
      (self'unchecked_access, processed, rearm_posted);
  end process_control_commands_for_test;

  procedure hold_next_command_callback_for_test (self : in out Context) is
    status : Clair.Status.Code;
  begin
    if self.backend_task = null or else self.backend_task'terminated then
      raise Program_Error with "Wayland callback hold needs a live executor";
    end if;
    self.command_callback_held_for_test := False;
    self.hold_command_callback_for_test := True;
    status := self.request_processing;
    if status /= Clair.Status.OK then
      self.hold_command_callback_for_test := False;
      raise Program_Error with "Cannot wake Wayland callback hold probe";
    end if;
  end hold_next_command_callback_for_test;

  function command_callback_is_held_for_test
    (self : Context) return Boolean is
  begin
    return self.command_callback_held_for_test;
  end command_callback_is_held_for_test;

  procedure release_command_callback_for_test (self : in out Context) is
  begin
    self.hold_command_callback_for_test := False;
  end release_command_callback_for_test;

  function shutdown_requested_for_test (self : Context) return Boolean is
  begin
    return Boolean(self.shutdown_requested);
  end shutdown_requested_for_test;

  procedure trigger_backend_loop_error_for_test (self : in out Context) is
    status : Clair.Status.Code;
  begin
    if self.backend_task = null or else self.backend_task'terminated then
      raise Program_Error with "Wayland executor is not alive";
    end if;
    self.backend_loop_error_seen_for_test := False;
    self.backend_loop_failure_requested_for_test := True;
    status := self.request_processing;
    if status /= Clair.Status.OK then
      self.backend_loop_failure_requested_for_test := False;
      raise Program_Error with "Failed to wake Wayland executor for loop fault";
    end if;
  end trigger_backend_loop_error_for_test;

  function backend_loop_error_seen_for_test
    (self : Context) return Boolean is
  begin
    return self.backend_loop_error_seen_for_test;
  end backend_loop_error_seen_for_test;

  procedure inject_terminal_backend_failure_for_test
    (self   : in out Context;
     status : Clair.Status.Code) is
  begin
    fail_wayland_backend (self'unchecked_access, status);
  end inject_terminal_backend_failure_for_test;

  function terminalize_repeat_failure_for_test
    (self   : in out Context;
     status : Clair.Status.Code) return Clair.Status.Code is
  begin
    return terminalize_repeat_failure (self'unchecked_access, status);
  end terminalize_repeat_failure_for_test;

  function signal_backend_shutdown_for_test
    (self : in out Context) return Clair.Status.Code is
  begin
    return signal_backend_shutdown (self);
  end signal_backend_shutdown_for_test;

  procedure reset_teardown_diagnostics_for_test (self : in out Context) is
  begin
    prepare_control_storage (self);
    self.teardown_diagnostics.value.reset;
  end reset_teardown_diagnostics_for_test;

  procedure record_teardown_cleanup_for_test
    (self   : in out Context;
     status : Clair.Status.Code) is
  begin
    prepare_control_storage (self);
    self.teardown_diagnostics.value.record_cleanup_operation (status);
  end record_teardown_cleanup_for_test;

  procedure mark_teardown_completed_for_test (self : in out Context) is
  begin
    prepare_control_storage (self);
    self.teardown_diagnostics.value.mark_completed;
  end mark_teardown_completed_for_test;

  function control_command_budget_for_test return Positive is
  begin
    return WAYLAND_CONTROL_COMMAND_BUDGET;
  end control_command_budget_for_test;

  procedure seed_disconnected_scale_proxies_for_test
    (self : in out Context) is
  begin
    self.display := System.NULL_ADDRESS;
    self.viewporter := System'to_address (16#1000#);
    self.viewporter_name := 17;
    self.fractional_scale_manager := System'to_address (16#2000#);
    self.fractional_scale_manager_name := 23;
  end seed_disconnected_scale_proxies_for_test;

  procedure clear_disconnected_scale_sentinels_for_test
    (self : in out Context) is
  begin
    -- Test-only fabricated addresses, never actual native proxy owners.
    self.viewporter := System.NULL_ADDRESS;
    self.viewporter_name := 0;
    self.fractional_scale_manager := System.NULL_ADDRESS;
    self.fractional_scale_manager_name := 0;
  end clear_disconnected_scale_sentinels_for_test;

  function optional_scale_proxies_retained_for_test
    (self : Context) return Boolean is
  begin
    return self.display = System.NULL_ADDRESS and then
      self.viewporter = System'to_address (16#1000#) and then
      self.viewporter_name = 17 and then
      self.fractional_scale_manager = System'to_address (16#2000#) and then
      self.fractional_scale_manager_name = 23;
  end optional_scale_proxies_retained_for_test;

  procedure seed_clipboard_protocol_support_for_test
    (self      : in out Context;
     supported : Boolean) is
  begin
    self.clipboard_protocol_supported := supported;
  end seed_clipboard_protocol_support_for_test;

  function c_clipboard_input_press_supplies_serial
    (pressed : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_input_press_supplies_serial_for_test";

  function c_clipboard_pointer_press_supplies_serial
    (pressed        : Interfaces.C.int;
     client_content : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name =>
         "guiyom_wayland_clipboard_pointer_press_supplies_serial_for_test";

  function c_clipboard_mime_rank
    (mime_type : Interfaces.C.Strings.chars_ptr) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_mime_rank_for_test";

  function c_clipboard_safe_write_closed_pipe return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_safe_write_closed_pipe_for_test";

  function c_clipboard_send_slot_count return Interfaces.Unsigned_32
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_send_slot_count_for_test";

  function c_clipboard_max_text_bytes return Interfaces.Unsigned_32
  with import, convention => c,
       external_name => "guiyom_wayland_clipboard_max_text_bytes_for_test";

  function clipboard_input_press_supplies_serial_for_test
    (pressed : Boolean) return Boolean is
  begin
    return c_clipboard_input_press_supplies_serial
      ((if pressed then 1 else 0)) /= 0;
  end clipboard_input_press_supplies_serial_for_test;

  function clipboard_pointer_press_supplies_serial_for_test
    (pressed        : Boolean;
     client_content : Boolean) return Boolean is
  begin
    return c_clipboard_pointer_press_supplies_serial
      ((if pressed then 1 else 0),
       (if client_content then 1 else 0)) /= 0;
  end clipboard_pointer_press_supplies_serial_for_test;

  function clipboard_mime_rank_for_test (mime_type : String) return Integer
  is
    value : Interfaces.C.Strings.chars_ptr :=
      Interfaces.C.Strings.New_String (mime_type);
    rank : Interfaces.C.int;
  begin
    rank := c_clipboard_mime_rank (value);
    Interfaces.C.Strings.Free (value);
    return Integer(rank);
  exception
    when others =>
      Interfaces.C.Strings.Free (value);
      raise;
  end clipboard_mime_rank_for_test;

  function clipboard_safe_write_closed_pipe_for_test return Boolean is
  begin
    return c_clipboard_safe_write_closed_pipe /= 0;
  end clipboard_safe_write_closed_pipe_for_test;

  function clipboard_send_slot_count_for_test return Natural is
  begin
    return Natural(c_clipboard_send_slot_count);
  end clipboard_send_slot_count_for_test;

  function clipboard_max_text_bytes_for_test return Natural is
  begin
    return Natural(c_clipboard_max_text_bytes);
  end clipboard_max_text_bytes_for_test;

  function batch_count (self : Context) return Natural is
  begin
    return self.native_staging.batch_count;
  end batch_count;

  function discrete_blocked (self : Context) return Boolean is
  begin
    return Guiyom.Protocol.Event_Staging.discrete_delivery_blocked
      (self.native_staging.events);
  end discrete_blocked;

  function delivery_pending (self : Context) return Boolean is
  begin
    return self.native_event_delivery_pending;
  end delivery_pending;

  function overflowed (self : Context) return Boolean is
  begin
    return self.native_staging.overflowed;
  end overflowed;

  function c_size_limits_to_geometry
    (csd_active              : Interfaces.C.int;
     minimum_width           : Interfaces.C.int;
     minimum_height          : Interfaces.C.int;
     maximum_width           : Interfaces.C.int;
     maximum_height          : Interfaces.C.int;
     geometry_minimum_width  : access Interfaces.C.int;
     geometry_minimum_height : access Interfaces.C.int;
     geometry_maximum_width  : access Interfaces.C.int;
     geometry_maximum_height : access Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_size_limits_to_geometry_for_test";

  procedure resolve_size_control_for_test
    (snapshot       : Guiyom.Window_Control.Size_Control_Snapshot;
     minimum_width  : out Interfaces.C.int;
     minimum_height : out Interfaces.C.int;
     maximum_width  : out Interfaces.C.int;
     maximum_height : out Interfaces.C.int) is
  begin
    resolve_size_control_for_native
      (snapshot, minimum_width, minimum_height,
       maximum_width, maximum_height);
  end resolve_size_control_for_test;

  procedure size_limits_to_geometry_for_test
    (csd_active              : Boolean;
     minimum_width           : Interfaces.C.int;
     minimum_height          : Interfaces.C.int;
     maximum_width           : Interfaces.C.int;
     maximum_height          : Interfaces.C.int;
     geometry_minimum_width  : out Interfaces.C.int;
     geometry_minimum_height : out Interfaces.C.int;
     geometry_maximum_width  : out Interfaces.C.int;
     geometry_maximum_height : out Interfaces.C.int;
     valid                   : out Boolean)
  is
    min_w : aliased Interfaces.C.int := 0;
    min_h : aliased Interfaces.C.int := 0;
    max_w : aliased Interfaces.C.int := 0;
    max_h : aliased Interfaces.C.int := 0;
  begin
    valid := c_size_limits_to_geometry
      ((if csd_active then 1 else 0), minimum_width, minimum_height,
       maximum_width, maximum_height, min_w'access, min_h'access,
       max_w'access, max_h'access) = 0;
    geometry_minimum_width  := min_w;
    geometry_minimum_height := min_h;
    geometry_maximum_width  := max_w;
    geometry_maximum_height := max_h;
  end size_limits_to_geometry_for_test;

  procedure resolve_configure_size
    (current_width    : Integer;
     current_height   : Integer;
     suggested_width  : Interfaces.C.int;
     suggested_height : Interfaces.C.int;
     resolved_width   : out Integer;
     resolved_height  : out Integer;
     resolved         : out Boolean;
     invalid          : out Boolean)
  is
    resolution : Configure_Size_Resolution;
  begin
    resolve_toplevel_configure_size
      (current_width, current_height, suggested_width, suggested_height,
       resolved_width, resolved_height, resolution);
    resolved := resolution = Configure_Size_Resolved;
    invalid  := resolution = Configure_Size_Invalid;
  end resolve_configure_size;

  procedure resolve_decoration_mode_for_test
    (mode        : Interfaces.C.unsigned;
     client_side : out Boolean;
     server_side : out Boolean;
     valid       : out Boolean)
  is
    resolved : Decoration_Mode;
  begin
    Guiyom.Display.Wayland.resolve_decoration_mode
      (mode, resolved, valid);
    client_side := valid and then resolved = Decoration_Client_Side;
    server_side := valid and then resolved = Decoration_Server_Side;
  end resolve_decoration_mode_for_test;

  function c_csd_metrics
    (client_width   : Interfaces.C.int;
     client_height  : Interfaces.C.int;
     surface_width  : access Interfaces.C.int;
     surface_height : access Interfaces.C.int;
     client_x       : access Interfaces.C.int;
     client_y       : access Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_csd_metrics_for_test";

  function c_axis_add
    (current : Interfaces.Integer_32;
     amount  : Interfaces.Integer_32) return Interfaces.Integer_32
  with import, convention => c,
       external_name => "guiyom_wayland_axis_add_for_test";

  function c_input_teardown_notifications
    (runtime_detach     : Interfaces.C.int;
     pointer_focused    : Interfaces.C.int;
     pointer_inside     : Interfaces.C.int;
     button_mask        : Interfaces.Unsigned_32;
     keyboard_focused   : Interfaces.C.int;
     pointer_cancel     : access Interfaces.C.int;
     keyboard_focus_out : access Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_input_teardown_notifications_for_test";

  function axis_add_for_test
    (current : Interfaces.Integer_32;
     amount  : Interfaces.Integer_32) return Interfaces.Integer_32 is
  begin
    return c_axis_add (current, amount);
  end axis_add_for_test;

  procedure input_teardown_notifications_for_test
    (runtime_detach     : Boolean;
     pointer_focused    : Boolean;
     pointer_inside     : Boolean;
     button_mask        : Interfaces.Unsigned_32;
     keyboard_focused   : Boolean;
     pointer_cancel     : out Boolean;
     keyboard_focus_out : out Boolean)
  is
    pointer_value  : aliased Interfaces.C.int := 0;
    keyboard_value : aliased Interfaces.C.int := 0;
    result : Interfaces.C.int;
  begin
    result := c_input_teardown_notifications
      (Boolean'pos(runtime_detach),
       Boolean'pos(pointer_focused),
       Boolean'pos(pointer_inside),
       button_mask,
       Boolean'pos(keyboard_focused),
       pointer_value'access,
       keyboard_value'access);
    if result /= 0 then
      raise Program_Error with "Wayland teardown notification probe failed";
    end if;
    pointer_cancel := pointer_value /= 0;
    keyboard_focus_out := keyboard_value /= 0;
  end input_teardown_notifications_for_test;

  function c_outer_outline_work
    (surface_width  : Interfaces.C.int;
     surface_height : Interfaces.C.int;
     radius         : Interfaces.C.int;
     thickness      : Interfaces.C.int) return Interfaces.Unsigned_64
  with import, convention => c,
       external_name => "guiyom_wayland_outer_outline_work_for_test";

  function outer_outline_work_for_test
    (surface_width  : Interfaces.C.int;
     surface_height : Interfaces.C.int;
     radius         : Interfaces.C.int;
     thickness      : Interfaces.C.int) return Interfaces.Unsigned_64 is
  begin
    return c_outer_outline_work
      (surface_width, surface_height, radius, thickness);
  end outer_outline_work_for_test;

  function c_csd_scaled_metrics
    (logical_client_width   : Interfaces.C.int;
     logical_client_height  : Interfaces.C.int;
     physical_client_width  : Interfaces.C.int;
     physical_client_height : Interfaces.C.int;
     numerator              : Interfaces.Unsigned_32;
     denominator            : Interfaces.Unsigned_32;
     physical_surface_width  : access Interfaces.C.int;
     physical_surface_height : access Interfaces.C.int;
     physical_client_x       : access Interfaces.C.int;
     physical_client_y       : access Interfaces.C.int;
     logical_surface_width   : access Interfaces.C.int;
     logical_surface_height  : access Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_csd_scaled_metrics_for_test";

  function c_csd_scaled_button_rect
    (logical_client_width   : Interfaces.C.int;
     logical_client_height  : Interfaces.C.int;
     physical_client_width  : Interfaces.C.int;
     physical_client_height : Interfaces.C.int;
     numerator              : Interfaces.Unsigned_32;
     denominator            : Interfaces.Unsigned_32;
     index_from_right       : Interfaces.C.int;
     left                   : access Interfaces.C.int;
     top                    : access Interfaces.C.int;
     width                  : access Interfaces.C.int;
     height                 : access Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_csd_scaled_button_rect_for_test";

  function c_csd_scaled_button_visual
    (logical_client_width   : Interfaces.C.int;
     logical_client_height  : Interfaces.C.int;
     physical_client_width  : Interfaces.C.int;
     physical_client_height : Interfaces.C.int;
     numerator              : Interfaces.Unsigned_32;
     denominator            : Interfaces.Unsigned_32;
     index_from_right       : Interfaces.C.int;
     pressed                : Interfaces.C.int;
     face_left              : access Interfaces.C.int;
     face_top               : access Interfaces.C.int;
     face_diameter          : access Interfaces.C.int;
     relief_top             : access Interfaces.C.int;
     visible_depth          : access Interfaces.C.int;
     press_offset           : access Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_csd_scaled_button_visual_for_test";

  function c_csd_hit_test
    (client_width  : Interfaces.C.int;
     client_height : Interfaces.C.int;
     x             : Interfaces.C.int;
     y             : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_csd_hit_test_for_test";

  function c_csd_hit_test_mode
    (client_width  : Interfaces.C.int;
     client_height : Interfaces.C.int;
     rounded       : Interfaces.C.int;
     x             : Interfaces.C.int;
     y             : Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_csd_hit_test_mode_for_test";

  function c_csd_cursor_shape
    (client_width  : Interfaces.C.int;
     client_height : Interfaces.C.int;
     x             : Interfaces.C.int;
     y             : Interfaces.C.int) return Interfaces.C.unsigned
  with import, convention => c,
       external_name => "guiyom_wayland_csd_cursor_shape_for_test";

  function c_csd_geometry_to_client
    (geometry_width  : Interfaces.C.int;
     geometry_height : Interfaces.C.int;
     client_width    : access Interfaces.C.int;
     client_height   : access Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_csd_geometry_to_client_for_test";

  function c_csd_window_geometry
    (client_width    : Interfaces.C.int;
     client_height   : Interfaces.C.int;
     geometry_x      : access Interfaces.C.int;
     geometry_y      : access Interfaces.C.int;
     geometry_width  : access Interfaces.C.int;
     geometry_height : access Interfaces.C.int) return Interfaces.C.int
  with import, convention => c,
       external_name => "guiyom_wayland_csd_window_geometry_for_test";

  procedure csd_metrics_for_test
    (client_width   : Interfaces.C.int;
     client_height  : Interfaces.C.int;
     surface_width  : out Interfaces.C.int;
     surface_height : out Interfaces.C.int;
     client_x       : out Interfaces.C.int;
     client_y       : out Interfaces.C.int;
     valid          : out Boolean)
  is
    width_value  : aliased Interfaces.C.int := 0;
    height_value : aliased Interfaces.C.int := 0;
    x_value      : aliased Interfaces.C.int := 0;
    y_value      : aliased Interfaces.C.int := 0;
  begin
    valid := c_csd_metrics
      (client_width, client_height, width_value'access, height_value'access,
       x_value'access, y_value'access) = 0;
    surface_width  := width_value;
    surface_height := height_value;
    client_x       := x_value;
    client_y       := y_value;
  end csd_metrics_for_test;

  function decoration_logical_extent_is_representable_for_test
    (value : Integer) return Boolean is
  begin
    return decoration_logical_extent_is_representable (value);
  end decoration_logical_extent_is_representable_for_test;

  procedure csd_scaled_metrics_for_test
    (logical_client_width   : Interfaces.C.int;
     logical_client_height  : Interfaces.C.int;
     physical_client_width  : Interfaces.C.int;
     physical_client_height : Interfaces.C.int;
     numerator              : Interfaces.Unsigned_32;
     denominator            : Interfaces.Unsigned_32;
     physical_surface_width  : out Interfaces.C.int;
     physical_surface_height : out Interfaces.C.int;
     physical_client_x       : out Interfaces.C.int;
     physical_client_y       : out Interfaces.C.int;
     logical_surface_width   : out Interfaces.C.int;
     logical_surface_height  : out Interfaces.C.int;
     valid                   : out Boolean)
  is
    psw : aliased Interfaces.C.int := 0;
    psh : aliased Interfaces.C.int := 0;
    pcx : aliased Interfaces.C.int := 0;
    pcy : aliased Interfaces.C.int := 0;
    lsw : aliased Interfaces.C.int := 0;
    lsh : aliased Interfaces.C.int := 0;
  begin
    valid := c_csd_scaled_metrics
      (logical_client_width, logical_client_height,
       physical_client_width, physical_client_height,
       numerator, denominator,
       psw'access, psh'access, pcx'access, pcy'access,
       lsw'access, lsh'access) = 0;
    physical_surface_width  := psw;
    physical_surface_height := psh;
    physical_client_x       := pcx;
    physical_client_y       := pcy;
    logical_surface_width   := lsw;
    logical_surface_height  := lsh;
  end csd_scaled_metrics_for_test;

  procedure csd_scaled_button_rect_for_test
    (logical_client_width   : Interfaces.C.int;
     logical_client_height  : Interfaces.C.int;
     physical_client_width  : Interfaces.C.int;
     physical_client_height : Interfaces.C.int;
     numerator              : Interfaces.Unsigned_32;
     denominator            : Interfaces.Unsigned_32;
     index_from_right       : Interfaces.C.int;
     left                   : out Interfaces.C.int;
     top                    : out Interfaces.C.int;
     width                  : out Interfaces.C.int;
     height                 : out Interfaces.C.int;
     valid                  : out Boolean)
  is
    left_value   : aliased Interfaces.C.int := 0;
    top_value    : aliased Interfaces.C.int := 0;
    width_value  : aliased Interfaces.C.int := 0;
    height_value : aliased Interfaces.C.int := 0;
  begin
    valid := c_csd_scaled_button_rect
      (logical_client_width, logical_client_height,
       physical_client_width, physical_client_height,
       numerator, denominator, index_from_right,
       left_value'access, top_value'access,
       width_value'access, height_value'access) = 0;
    left := left_value;
    top := top_value;
    width := width_value;
    height := height_value;
  end csd_scaled_button_rect_for_test;

  procedure csd_scaled_button_visual_for_test
    (logical_client_width   : Interfaces.C.int;
     logical_client_height  : Interfaces.C.int;
     physical_client_width  : Interfaces.C.int;
     physical_client_height : Interfaces.C.int;
     numerator              : Interfaces.Unsigned_32;
     denominator            : Interfaces.Unsigned_32;
     index_from_right       : Interfaces.C.int;
     pressed                : Boolean;
     face_left              : out Interfaces.C.int;
     face_top               : out Interfaces.C.int;
     face_diameter          : out Interfaces.C.int;
     relief_top             : out Interfaces.C.int;
     visible_depth          : out Interfaces.C.int;
     press_offset           : out Interfaces.C.int;
     valid                  : out Boolean)
  is
    left_value          : aliased Interfaces.C.int := 0;
    top_value           : aliased Interfaces.C.int := 0;
    diameter_value      : aliased Interfaces.C.int := 0;
    relief_top_value    : aliased Interfaces.C.int := 0;
    visible_depth_value : aliased Interfaces.C.int := 0;
    press_offset_value  : aliased Interfaces.C.int := 0;
  begin
    valid := c_csd_scaled_button_visual
      (logical_client_width, logical_client_height,
       physical_client_width, physical_client_height,
       numerator, denominator, index_from_right,
       (if pressed then 1 else 0),
       left_value'access, top_value'access, diameter_value'access,
       relief_top_value'access, visible_depth_value'access,
       press_offset_value'access) = 0;
    face_left := left_value;
    face_top := top_value;
    face_diameter := diameter_value;
    relief_top := relief_top_value;
    visible_depth := visible_depth_value;
    press_offset := press_offset_value;
  end csd_scaled_button_visual_for_test;

  function csd_hit_test_for_test
    (client_width  : Interfaces.C.int;
     client_height : Interfaces.C.int;
     x             : Interfaces.C.int;
     y             : Interfaces.C.int) return Interfaces.C.int is
  begin
    return c_csd_hit_test (client_width, client_height, x, y);
  end csd_hit_test_for_test;

  function csd_hit_test_mode_for_test
    (client_width  : Interfaces.C.int;
     client_height : Interfaces.C.int;
     rounded       : Boolean;
     x             : Interfaces.C.int;
     y             : Interfaces.C.int) return Interfaces.C.int is
  begin
    return c_csd_hit_test_mode
      (client_width, client_height, (if rounded then 1 else 0), x, y);
  end csd_hit_test_mode_for_test;

  function csd_cursor_shape_for_test
    (client_width  : Interfaces.C.int;
     client_height : Interfaces.C.int;
     x             : Interfaces.C.int;
     y             : Interfaces.C.int) return Interfaces.C.unsigned is
  begin
    return c_csd_cursor_shape (client_width, client_height, x, y);
  end csd_cursor_shape_for_test;

  procedure csd_geometry_to_client_for_test
    (geometry_width  : Interfaces.C.int;
     geometry_height : Interfaces.C.int;
     client_width    : out Interfaces.C.int;
     client_height   : out Interfaces.C.int;
     valid           : out Boolean)
  is
    width_value  : aliased Interfaces.C.int := 0;
    height_value : aliased Interfaces.C.int := 0;
  begin
    valid := c_csd_geometry_to_client
      (geometry_width, geometry_height,
       width_value'access, height_value'access) = 0;
    client_width  := width_value;
    client_height := height_value;
  end csd_geometry_to_client_for_test;

  procedure csd_window_geometry_for_test
    (client_width    : Interfaces.C.int;
     client_height   : Interfaces.C.int;
     geometry_x      : out Interfaces.C.int;
     geometry_y      : out Interfaces.C.int;
     geometry_width  : out Interfaces.C.int;
     geometry_height : out Interfaces.C.int;
     valid           : out Boolean)
  is
    x_value      : aliased Interfaces.C.int := 0;
    y_value      : aliased Interfaces.C.int := 0;
    width_value  : aliased Interfaces.C.int := 0;
    height_value : aliased Interfaces.C.int := 0;
  begin
    valid := c_csd_window_geometry
      (client_width, client_height, x_value'access, y_value'access,
       width_value'access, height_value'access) = 0;
    geometry_x      := x_value;
    geometry_y      := y_value;
    geometry_width  := width_value;
    geometry_height := height_value;
  end csd_window_geometry_for_test;

end Guiyom.Display.Wayland.Tester;
