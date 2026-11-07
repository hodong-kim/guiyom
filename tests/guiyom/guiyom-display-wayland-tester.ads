-- ============================================================================
-- guiyom-display-wayland-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Clair.Status;
with Guiyom.Events;
with Interfaces;
with Interfaces.C;
with Guiyom.Window_Control;
with Guiyom.Raster_Allocation;

package Guiyom.Display.Wayland.Tester is

  procedure exercise_transient_mapping_for_test
    (first_map, stable_frame, remap, failure_preserved : out Boolean);

  type Raster_Cache_Reservation_Fixture is limited private;

  function set_raster_cache_reservation_for_test
    (self    : in out Context;
     fixture : in out Raster_Cache_Reservation_Fixture;
     amount  : Guiyom.Raster_Allocation_Byte_Count) return Boolean;

  procedure release_raster_cache_for_test
    (fixture : in out Raster_Cache_Reservation_Fixture);

  function raster_cache_reserved_bytes_for_test
    (fixture : Raster_Cache_Reservation_Fixture)
     return Guiyom.Raster_Allocation_Byte_Count;

  procedure exercise_uncertain_shm_cleanup_for_test
    (self           : in out Context;
     amount         : Guiyom.Raster_Allocation_Byte_Count;
     cleanup_failed : out Boolean;
     retained_bytes : out Guiyom.Raster_Allocation_Byte_Count);

  procedure inject_native_event
    (self  : in out Context;
     event : Guiyom.Events.Event);

  procedure drain_native_events (self : in out Context);

  procedure inject_toplevel_close_for_test
    (self   : in out Context;
     handle : Guiyom.Window_Handle);

  procedure process_control_commands_for_test
    (self         : in out Context;
     processed    : out Natural;
     rearm_posted : out Boolean);

  procedure hold_next_command_callback_for_test (self : in out Context);
  function command_callback_is_held_for_test
    (self : Context) return Boolean;
  procedure release_command_callback_for_test (self : in out Context);
  function shutdown_requested_for_test (self : Context) return Boolean;

  procedure trigger_backend_loop_error_for_test (self : in out Context);
  function backend_loop_error_seen_for_test
    (self : Context) return Boolean;

  procedure inject_terminal_backend_failure_for_test
    (self   : in out Context;
     status : Clair.Status.Code);

  function terminalize_repeat_failure_for_test
    (self   : in out Context;
     status : Clair.Status.Code) return Clair.Status.Code;

  function signal_backend_shutdown_for_test
    (self : in out Context) return Clair.Status.Code;

  procedure reset_teardown_diagnostics_for_test (self : in out Context);

  procedure record_teardown_cleanup_for_test
    (self   : in out Context;
     status : Clair.Status.Code);

  procedure mark_teardown_completed_for_test (self : in out Context);

  function control_command_budget_for_test return Positive;

  procedure seed_disconnected_scale_proxies_for_test
    (self : in out Context);

  procedure clear_disconnected_scale_sentinels_for_test
    (self : in out Context);

  function optional_scale_proxies_retained_for_test
    (self : Context) return Boolean;

  procedure seed_clipboard_protocol_support_for_test
    (self      : in out Context;
     supported : Boolean);

  function clipboard_input_press_supplies_serial_for_test
    (pressed : Boolean) return Boolean;
  function clipboard_pointer_press_supplies_serial_for_test
    (pressed        : Boolean;
     client_content : Boolean) return Boolean;
  function clipboard_mime_rank_for_test (mime_type : String) return Integer;
  function clipboard_safe_write_closed_pipe_for_test return Boolean;
  function clipboard_send_slot_count_for_test return Natural;
  function clipboard_max_text_bytes_for_test return Natural;

  function batch_count (self : Context) return Natural;
  function discrete_blocked (self : Context) return Boolean;
  function delivery_pending (self : Context) return Boolean;
  function overflowed (self : Context) return Boolean;

  procedure resolve_configure_size
    (current_width    : Integer;
     current_height   : Integer;
     suggested_width  : Interfaces.C.int;
     suggested_height : Interfaces.C.int;
     resolved_width   : out Integer;
     resolved_height  : out Integer;
     resolved         : out Boolean;
     invalid          : out Boolean);

  procedure resolve_decoration_mode_for_test
    (mode        : Interfaces.C.unsigned;
     client_side : out Boolean;
     server_side : out Boolean;
     valid       : out Boolean);

  procedure resolve_size_control_for_test
    (snapshot       : Guiyom.Window_Control.Size_Control_Snapshot;
     minimum_width  : out Interfaces.C.int;
     minimum_height : out Interfaces.C.int;
     maximum_width  : out Interfaces.C.int;
     maximum_height : out Interfaces.C.int);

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
     valid                   : out Boolean);

  procedure csd_metrics_for_test
    (client_width   : Interfaces.C.int;
     client_height  : Interfaces.C.int;
     surface_width  : out Interfaces.C.int;
     surface_height : out Interfaces.C.int;
     client_x       : out Interfaces.C.int;
     client_y       : out Interfaces.C.int;
     valid          : out Boolean);

  function axis_add_for_test
    (current : Interfaces.Integer_32;
     amount  : Interfaces.Integer_32) return Interfaces.Integer_32;

  procedure input_teardown_notifications_for_test
    (runtime_detach    : Boolean;
     pointer_focused   : Boolean;
     pointer_inside    : Boolean;
     button_mask       : Interfaces.Unsigned_32;
     keyboard_focused  : Boolean;
     pointer_cancel    : out Boolean;
     keyboard_focus_out : out Boolean);

  function outer_outline_work_for_test
    (surface_width  : Interfaces.C.int;
     surface_height : Interfaces.C.int;
     radius         : Interfaces.C.int;
     thickness      : Interfaces.C.int) return Interfaces.Unsigned_64;

  function decoration_logical_extent_is_representable_for_test
    (value : Integer) return Boolean;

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
     valid                   : out Boolean);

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
     valid                  : out Boolean);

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
     valid                  : out Boolean);

  function csd_hit_test_for_test
    (client_width  : Interfaces.C.int;
     client_height : Interfaces.C.int;
     x             : Interfaces.C.int;
     y             : Interfaces.C.int) return Interfaces.C.int;

  function csd_hit_test_mode_for_test
    (client_width  : Interfaces.C.int;
     client_height : Interfaces.C.int;
     rounded       : Boolean;
     x             : Interfaces.C.int;
     y             : Interfaces.C.int) return Interfaces.C.int;

  function csd_cursor_shape_for_test
    (client_width  : Interfaces.C.int;
     client_height : Interfaces.C.int;
     x             : Interfaces.C.int;
     y             : Interfaces.C.int) return Interfaces.C.unsigned;

  procedure csd_geometry_to_client_for_test
    (geometry_width  : Interfaces.C.int;
     geometry_height : Interfaces.C.int;
     client_width    : out Interfaces.C.int;
     client_height   : out Interfaces.C.int;
     valid           : out Boolean);

  procedure csd_window_geometry_for_test
    (client_width    : Interfaces.C.int;
     client_height   : Interfaces.C.int;
     geometry_x      : out Interfaces.C.int;
     geometry_y      : out Interfaces.C.int;
     geometry_width  : out Interfaces.C.int;
     geometry_height : out Interfaces.C.int;
     valid           : out Boolean);

private

  type Raster_Cache_Reservation_Fixture is limited record
    token : Guiyom.Raster_Allocation.Reservation;
  end record;

end Guiyom.Display.Wayland.Tester;
