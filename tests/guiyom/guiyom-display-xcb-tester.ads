-- ============================================================================
-- guiyom-display-xcb-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Events;
with Interfaces;
with Interfaces.C;

package Guiyom.Display.XCB.Tester is

  -- Configure before publishing any ordinary Window/Show command.
  procedure enable_ordinary_menu_for_test (self : in out Context);
  -- Before startup only, on the actual Context subsequently owned by Session.
  procedure force_legacy_autorepeat_for_test (self : in out Context);
  -- One-shot initial post-pointer or active-refresh pre-Show boundary.
  -- Keep storage alive through completed or confirmed backend shutdown.
  type Ordinary_Prepare_Barrier is limited private;
  procedure hold_ordinary_prepare
    (self : in out Context; barrier : aliased in out Ordinary_Prepare_Barrier);
  function ordinary_prepare_entered (barrier : Ordinary_Prepare_Barrier) return Boolean;
  procedure release_ordinary_prepare (barrier : in out Ordinary_Prepare_Barrier);
  function ordinary_prepare_completed (barrier : Ordinary_Prepare_Barrier) return Boolean;


  -- Caller owns the unpublished backend Context, never a running task.
  -- A dedicated fixture owns native ingress from startup to shutdown.
  -- Must be selected before native initialization; never stops a live worker.
  procedure use_manual_native_ingress_for_test (self : in out Context);

  procedure enqueue_native_button_backlog_for_test
    (self : in out Context; handle : Guiyom.Window_Handle; count : Positive);
  procedure poll_native_ingress_for_test (self : in out Context);
  procedure capture_anchor_input_for_test
    (self : in out Context; handle : Guiyom.Window_Handle;
     pending : out Boolean; revision : out Guiyom.Window_Control.Control_Revision);

  -- Produce mismatched provenance without mutating the immutable Display binding.
  function anchor_with_provenance_for_test
    (anchor : Guiyom.Desktop_Anchor; owner : System.Address;
     generation : Interfaces.Unsigned_64) return Guiyom.Desktop_Anchor;

  function native_root_for_anchor_test (self : Context)
    return Interfaces.Unsigned_32;

  type WM_Atom_Timings is array (Boolean) of Duration;
  type WM_Atom_Observations is record
    valid : Boolean := True;
    seconds : WM_Atom_Timings := [others => 0.0];
  end record;
  function wm_atom_initialization_for_test return WM_Atom_Observations;

  type Sync_Update_Counts is array (Positive range 1 .. 6) of Natural;
  type Sync_Tail_Observations is record
    updates : Sync_Update_Counts := [others => 0];
    values_match : Boolean := True;
    reset_clears_request : Boolean := False;
    flush_failure_preserves_request : Boolean := False;
  end record;
  function exercise_sync_tail_for_test return Sync_Tail_Observations;

  function native_transient_matches
    (self : in out Context; child, parent : Guiyom.Window_Handle) return Boolean;
  function native_modal_hint
    (self : in out Context; child : Guiyom.Window_Handle) return Boolean;


  -- One-shot native WM observation. Separate absent properties from failed
  -- reads, and report the exact transient target instead of a combined
  -- Boolean whose failing property cannot be identified.
  type Native_Modal_Relation_View is record
    child_xid         : Interfaces.C.unsigned := 0;
    expected_xid      : Interfaces.C.unsigned := 0;
    modal_known       : Boolean := False;
    modal_present     : Boolean := False;
    transient_known   : Boolean := False;
    transient_present : Boolean := False;
    transient_xid     : Interfaces.C.unsigned := 0;
    map_known         : Boolean := False;
    mapped            : Boolean := False;
  end record;

  function capture_native_modal_relation_for_test
    (self   : in out Context;
     child  : Guiyom.Window_Handle;
     parent : Guiyom.Window_Handle) return Native_Modal_Relation_View;


  -- Exposes XCB display backend diagnostics for white-box tests.
  -- This package is not used by production code.

  function provider_reference_count (owner : Provider_Owner) return Natural;
  function provider_live_instance_count (owner : Provider_Owner) return Natural;
  function provider_initialization_count (owner : Provider_Owner)
  return Natural;
  function provider_finalization_count (owner : Provider_Owner) return Natural;
  function provider_has_fault (owner : Provider_Owner) return Boolean;

  procedure reset_provider_diagnostics (owner : in out Provider_Owner);

  function backend_task_crash_count (self : Context) return Natural;

  procedure trigger_executor_fatal_for_test (self : in out Context);
  procedure fail_startup_after_watches_for_test (self : in out Context);
  function executor_terminated_for_test (self : Context) return Boolean;

  procedure trigger_backend_loop_error_for_test (self : in out Context);
  function backend_loop_error_seen_for_test (self : Context) return Boolean;

  function cleanup_finished_for_test (self : Context) return Boolean;
  function cleanup_finalize_ok_for_test (self : Context) return Boolean;

  type Exit_Barrier is limited private;
  -- Arm before shutdown. Keep the barrier alive until exit_completed is true.
  procedure hold_after_stop
    (self : in out Context; barrier : aliased in out Exit_Barrier);
  function stop_returned (barrier : Exit_Barrier) return Boolean;
  procedure release_exit (barrier : in out Exit_Barrier);
  function exit_completed (barrier : Exit_Barrier) return Boolean;

  -- Removes Guiyom's binding to one native resource without retiring the
  -- generated Window handle. The prior unmapped X resource remains
  -- connection-owned until XCB teardown.
  procedure drop_native_resource_for_recovery
    (self   : in out Context;
     handle : Guiyom.Window_Handle);

  type Pointer_Projection_Kind is
    (Motion_Then_Enter, Left_Button_Press);

  -- Publishes one bounded test-only pointer projection request. The request is
  -- consumed by the XCB backend task on its next command-channel wakeup so
  -- Event_Staging retains its single-writer execution-domain contract.
  procedure submit_pointer_projection_for_test
    (self           : in out Context;
     kind           : Pointer_Projection_Kind;
     xid            : Interfaces.C.unsigned;
     handle         : Guiyom.Window_Handle;
     logical_x      : Guiyom.Coord;
     logical_y      : Guiyom.Coord;
     prime_surface  : Boolean;
     surface_width  : Interfaces.C.unsigned_short;
     surface_height : Interfaces.C.unsigned_short;
     accepted       : out Boolean);

  procedure reset_pointer_projection_probe_for_test (self : in out Context);

  procedure capture_pointer_projection_probe_for_test
    (self      : in out Context;
     completed : out Boolean;
     admitted  : out Boolean);

  type Native_Realization_Diagnostics is record
    show_window_calls            : Natural := 0;
    hide_window_calls            : Natural := 0;
    successful_map_requests      : Natural := 0;
    map_notifications            : Natural := 0;
    resolved_map_notifications   : Natural := 0;
    realized_publish_attempts    : Natural := 0;
    realized_events_enqueued     : Natural := 0;
    xcb_watch_callbacks          : Natural := 0;
    raw_events                   : Natural := 0;
    direct_key_releases_enqueued  : Natural := 0;
    legacy_repeats_filtered      : Natural := 0;
    managed_configure_events     : Natural := 0;
    sync_requests                : Natural := 0;
    sync_counter_updates         : Natural := 0;
  end record;

  function capture_native_realization_diagnostics
    (self : Guiyom.Display.Context'class)
     return Native_Realization_Diagnostics;

  -- Atomic backend-owned ingress observation; paired with the read-only
  -- native callback count to prove transport watch suspension.
  function native_input_ingress_blocked_for_test
    (self : Context) return Boolean;

  procedure block_after_realization_publish_for_test
    (self : in out Guiyom.Display.Context'class);

  function realization_publish_barrier_entered_for_test
    (self : Guiyom.Display.Context'class) return Boolean;

  procedure release_realization_publish_barrier_for_test
    (self : in out Guiyom.Display.Context'class);

  type Native_Map_State_View is
    (Map_State_Query_Failed,
     Native_Unmapped,
     Native_Unviewable,
     Native_Viewable);

  function observe_native_map_state (native_handle : System.Address)
     return Native_Map_State_View;

  type Native_Wm_State_View is
    (Wm_State_Query_Failed,
     Wm_State_Absent,
     Wm_State_Withdrawn,
     Wm_State_Normal,
     Wm_State_Iconic,
     Wm_State_Other);

  function observe_native_wm_state (native_handle : System.Address)
     return Native_Wm_State_View;

  type Native_Ewmh_Visibility_View is
    (Ewmh_Visibility_Query_Failed,
     Ewmh_Showing_Desktop,
     Ewmh_Hidden,
     Ewmh_Other_Desktop,
     Ewmh_Current_Desktop_Not_Hidden,
     Ewmh_Desktop_Unknown_Not_Hidden);

  function observe_native_ewmh_visibility (native_handle : System.Address)
     return Native_Ewmh_Visibility_View;

  type Initial_Display_Scale_Source_View is
    (Display_Unresolved_Source,
     Display_XSettings_Gdk_Source,
     Display_Default_Fallback_Source);

  type Initial_Font_Scale_Source_View is
    (Font_Unresolved_Source,
     Font_XSettings_Unscaled_DPI_Source,
     Font_XSettings_Xft_DPI_Source,
     Font_Default_Fallback_Source);

  procedure configure_initial_scale_from_xsettings_for_test
    (self   : in out Context;
     data   : System.Address;
     length : Natural;
     parsed : out Boolean);

  procedure apply_xsettings_scales_from_data_for_test
    (self   : in out Context;
     data   : System.Address;
     length : Natural;
     parsed : out Boolean);

  function initial_display_scale_source_for_test (self : Context)
  return Initial_Display_Scale_Source_View;

  function initial_font_scale_source_for_test (self : Context)
  return Initial_Font_Scale_Source_View;

  function initial_scales_for_test (self : Context) return Guiyom.Scale_Set;

  function creation_physical_pixel_for_test
    (self  : Context;
     value : Integer) return Integer;

  procedure initialize_surface_scale_state_for_test
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     scale  : Guiyom.Rational_Scale);

  procedure initialize_surface_scales_state_for_test
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     scales : Guiyom.Scale_Set);

  procedure begin_surface_scale_transition_for_test
    (self             : in out Context;
     handle           : Guiyom.Window_Handle;
     scale            : Guiyom.Rational_Scale;
     request_sequence : Interfaces.Unsigned_32;
     logical_width    : Guiyom.Coord;
     logical_height   : Guiyom.Coord);

  procedure begin_surface_scales_transition_for_test
    (self             : in out Context;
     handle           : Guiyom.Window_Handle;
     scales           : Guiyom.Scale_Set;
     request_sequence : Interfaces.Unsigned_32;
     logical_width    : Guiyom.Coord;
     logical_height   : Guiyom.Coord);

  procedure begin_surface_size_request_for_test
    (self             : in out Context;
     handle           : Guiyom.Window_Handle;
     scale            : Guiyom.Rational_Scale;
     request_sequence : Interfaces.Unsigned_32;
     logical_width    : Guiyom.Coord;
     logical_height   : Guiyom.Coord);

  function surface_configure_scale_for_test
    (self   : in out Context;
     handle : Guiyom.Window_Handle) return Guiyom.Rational_Scale;

  function sequence_has_reached_for_test
    (observed  : Interfaces.Unsigned_32;
     requested : Interfaces.Unsigned_32) return Boolean;

  function surface_active_scale_for_test
    (self   : Context;
     handle : Guiyom.Window_Handle) return Guiyom.Rational_Scale;

  function surface_active_scales_for_test
    (self   : Context;
     handle : Guiyom.Window_Handle) return Guiyom.Scale_Set;

  function surface_transition_pending_for_test
    (self   : Context;
     handle : Guiyom.Window_Handle) return Boolean;

  type Geometry_Query_Floor_View is record
    valid : Boolean;
    sequence : Interfaces.Unsigned_32;
  end record;

  function geometry_query_floor_for_test
    (self : Context; handle : Guiyom.Window_Handle)
     return Geometry_Query_Floor_View;

  procedure set_geometry_query_floor_for_test
    (self : in out Context; handle : Guiyom.Window_Handle;
     sequence : Interfaces.Unsigned_32);

  function surface_reconfigure_required_for_test
    (self   : Context;
     handle : Guiyom.Window_Handle) return Boolean;

  function scale_transition_active_for_test (self : Context) return Boolean;

  function scale_transition_target_for_test (self : Context)
  return Guiyom.Rational_Scale;

  function scale_transition_target_scales_for_test (self : Context)
  return Guiyom.Scale_Set;

  procedure prepare_surface_resource_for_test
    (self          : in out Context;
     handle        : Guiyom.Window_Handle;
     native_handle : System.Address;
     width         : Integer;
     height        : Integer);

  procedure process_scale_transition_batch_for_test (self : in out Context);

  function native_event_delivery_pending_for_test
    (self : Context) return Boolean;

  procedure flush_staged_events_for_test (self : in out Context);

  function native_window_create_count (self : Context) return Natural;

  procedure invalidate_auxiliary_role_atom_for_test (self : in out Context);

  procedure set_root_usable_area_for_test
    (self            : in out Context;
     current_desktop : Interfaces.Unsigned_32;
     x               : Interfaces.Unsigned_32;
     y               : Interfaces.Unsigned_32;
     width           : Interfaces.Unsigned_32;
     height          : Interfaces.Unsigned_32;
     installed       : out Boolean);

  procedure clear_root_usable_area_for_test (self : in out Context);

  function observe_native_undecorated_hint
    (native_handle : System.Address) return Boolean;

  -- Observes the complete XCB mapping used by
  -- Non_Activating_Auxiliary_Window.
  function observe_native_auxiliary_role_hints
    (native_handle : System.Address) return Boolean;

  function configure_window_call_count (self : Context) return Natural;

  function last_configure_mask (self : Context)
  return Interfaces.C.unsigned_short;

  function last_configure_x (self : Context) return Interfaces.Integer_32;

  function last_configure_y (self : Context) return Interfaces.Integer_32;

  function size_configure_call_count (self : Context) return Natural;
  function last_size_configure_mask (self : Context)
  return Interfaces.C.unsigned_short;
  function last_size_configure_width (self : Context) return Integer;
  function last_size_configure_height (self : Context) return Integer;

  function size_hint_write_count (self : Context) return Natural;
  function last_size_hint_flags (self : Context) return Interfaces.Unsigned_32;
  function last_size_hint_min_width (self : Context) return Integer;
  function last_size_hint_min_height (self : Context) return Integer;
  function last_size_hint_max_width (self : Context) return Integer;
  function last_size_hint_max_height (self : Context) return Integer;

  procedure process_allocated_event_with_injected_failure
    (self               : in out Context;
     catch_event_errors : Boolean;
     raised             : out Boolean;
     released           : out Boolean);

  procedure register_xid_for_test
    (self   : in out Context;
     xid    : Interfaces.C.unsigned;
     handle : Guiyom.Window_Handle);

  procedure unregister_xid_for_test
    (self : in out Context;
     xid  : Interfaces.C.unsigned);

  procedure set_display_scale_for_test
    (self  : in out Context;
     scale : Guiyom.Rational_Scale);

  procedure process_motion_event_for_test
    (self   : in out Context;
     xid    : Interfaces.C.unsigned;
     x      : Interfaces.C.short;
     y      : Interfaces.C.short;
     queued : out Boolean);

  procedure process_button_event_for_test
    (self    : in out Context;
     xid     : Interfaces.C.unsigned;
     x       : Interfaces.C.short;
     y       : Interfaces.C.short;
     detail  : Interfaces.C.unsigned_char;
     pressed : Boolean;
     queued  : out Boolean;
     raw_state : Interfaces.C.unsigned_short := 0);

  procedure process_key_event_for_test
    (self      : in out Context;
     xid       : Interfaces.C.unsigned;
     detail    : Interfaces.C.unsigned_char;
     raw_state : Interfaces.C.unsigned_short;
     pressed   : Boolean);

  procedure process_focus_out_event_for_test
    (self   : in out Context;
     handle : Guiyom.Window_Handle);

  procedure process_crossing_event_for_test
    (self   : in out Context;
     xid    : Interfaces.C.unsigned;
     kind   : Guiyom.Events.Event_Type;
     queued : out Boolean);

  procedure process_configure_event_for_test
    (self          : in out Context;
     xid           : Interfaces.C.unsigned;
     width         : Interfaces.C.unsigned_short;
     height        : Interfaces.C.unsigned_short;
     queued        : out Boolean;
     full_sequence : Interfaces.Unsigned_32 := 0);

  procedure process_destroy_notify_for_test
    (self : in out Context;
     xid  : Interfaces.C.unsigned);

  procedure set_sync_counter_for_test
    (self    : in out Context;
     handle  : Guiyom.Window_Handle;
     counter : Interfaces.C.unsigned);

  function sync_counter_for_test
    (self   : Context;
     handle : Guiyom.Window_Handle) return Interfaces.C.unsigned;

  function is_synthetic_autorepeat_pair_for_test
    (release_xid    : Interfaces.C.unsigned;
     release_detail : Interfaces.C.unsigned_char;
     release_time   : Interfaces.C.unsigned;
     press_xid      : Interfaces.C.unsigned;
     press_detail   : Interfaces.C.unsigned_char;
     press_time     : Interfaces.C.unsigned) return Boolean;

  function modifier_observation_for_test
    (raw_state  : Interfaces.C.unsigned_short;
     alt_known  : Boolean;
     alt_active : Boolean) return Guiyom.Events.Modifier_Observation;

  function logical_key_observation_for_test
    (xkb_available : Boolean;
     group_known   : Boolean;
     keysym        : Interfaces.Unsigned_32)
     return Guiyom.Events.Logical_Key_Observation;

  function two_alt_keys_preserve_active_state_for_test
    (first  : Interfaces.C.unsigned_char;
     second : Interfaces.C.unsigned_char) return Boolean;

  function xkb_per_client_cookie_object_size_for_test return Natural;
  function xkb_per_client_reply_object_size_for_test return Natural;
  function xkb_get_state_cookie_object_size_for_test return Natural;
  function xkb_get_state_reply_object_size_for_test return Natural;
  function query_keymap_cookie_object_size_for_test return Natural;
  function query_keymap_reply_object_size_for_test return Natural;
  function xkb_state_notify_object_size_for_test return Natural;

  function xkb_event_sync_enabled_for_test (self : Context) return Boolean;
  function xkb_group_state_known_for_test (self : Context) return Boolean;
  function alt_state_known_for_test (self : Context) return Boolean;
  function detectable_autorepeat_for_test (self : Context) return Boolean;

private

  type Ordinary_Prepare_Barrier is limited record
    state : aliased Present_Test_Barrier_State;
  end record;

  type Exit_Barrier is limited record
    state : aliased Backend_Exit_Test_Barrier;
  end record;

end Guiyom.Display.XCB.Tester;
