-- ============================================================================
-- guiyom-widget-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Ada.Real_Time;
with Interfaces;
with Guiyom.Text_Input;
with System;
with Guiyom.Widget.Scroll;
with Guiyom.Protocol.Window_Lifecycle;

with Guiyom.Protocol.Locking;

package Guiyom.Widget.Tester is

  type Time_Sample_Array is
    array (Positive range <>) of Ada.Real_Time.Time;
  type Time_Sample_Array_Access is access all Time_Sample_Array;

  function create_focus_projection_probe
    (finalize_counter     : access Natural;
     reclaim_counter      : access Natural;
     activated            : access Natural;
     deactivated          : access Natural;
     destroy_on_focus_out : access Guiyom.Widget.Widget_Access := null)
  return Guiyom.Widget.Widget_Access;

  procedure fail_next_projection_retirement_for_test
    (self : in out Guiyom.Widget.Object'class);
  function projection_activation_for_test
    (self : in out Guiyom.Widget.Object'class)
  return Interfaces.Unsigned_64;

  function reserve_text_focus_for_test
    (self           : not null Guiyom.Widget.Widget_Access;
     owner_boundary : Guiyom.Widget.Widget_Access)
  return Guiyom.Text_Input.Activation_Epoch;

  function activate_text_focus_for_test
    (self           : not null Guiyom.Widget.Widget_Access;
     owner_boundary : Guiyom.Widget.Widget_Access;
     activation     : Guiyom.Text_Input.Activation_Epoch)
  return Guiyom.Text_Input.Activation_Epoch;

  function invoke_text_focus_for_test
    (self                : not null Guiyom.Widget.Widget_Access;
     focused             : Boolean;
     expected_activation : Guiyom.Text_Input.Activation_Epoch)
  return Guiyom.Text_Input.Activation_Epoch;

  procedure reconcile_text_focus_for_test
    (self : in out Guiyom.Widget.Object'class);

  function create_probe (finalize_counter : access Natural)
  return Guiyom.Widget.Widget_Access;


  function create_teardown_admission_probe
    (finalize_counter   : access Natural;
     teardown_saw_alive : access Boolean)
     return Guiyom.Widget.Widget_Access;

  function create_retrying_finalize_probe
    (pre_count        : access Natural;
     post_count       : access Natural;
     fail_pre_once    : Boolean;
     fail_post_once   : Boolean;
     reenter_pre_once : Boolean := False)
     return Guiyom.Widget.Widget_Access;

  -- Test-only callback runs after reclaim commitment and before physical
  -- free. Its fixture and borrowed observations must outlive the probe. A
  -- callback must catch its own exceptions so the ordinary probe still frees.
  type Reclaim_Probe_Hook is access procedure;
  function create_reclaim_probe
    (finalize_counter : access Natural;
     reclaim_counter  : access Natural;
     reclaim_hook : Reclaim_Probe_Hook := null)
    return Guiyom.Widget.Widget_Access;

  -- Inject a failure after the Widget's logical reclaim has committed.
  -- The caller must treat that Widget as terminal/ownership-ambiguous.
  function create_reclaim_failure_probe
    (finalize_counter : access Natural;
     reclaim_counter  : access Natural) return Guiyom.Widget.Widget_Access;

  -- Disposes only a known injected pre-free failure after terminal reclaim.
  -- This pointer slot is cleared before physical deallocation, even on failure.
  procedure dispose_reclaim_failure_for_test
    (self : not null access Guiyom.Widget.Widget_Access);

  function create_finalize_rejecting_reclaim_probe
    (finalize_counter : access Natural;
     reclaim_counter  : access Natural) return Guiyom.Widget.Widget_Access;

  function create_theme_capture_trap (capture_counter : access Natural)
     return Guiyom.Widget.Widget_Access;

  function create_theme_activity_probe
    (cache_invalidation_counter : access Natural;
     measure_counter            : access Natural;
     arrange_counter            : access Natural;
     draw_counter               : access Natural;
     observation_counter        : access Natural)
     return Guiyom.Widget.Widget_Access;

  -- Borrowed callback: the caller keeps its subprogram environment alive until
  -- the probe is destroyed. Null leaves ordinary probe behavior unchanged.
  type Root_Layout_Callback is access procedure;

  -- Test-only root endpoint for exercising the non-virtual Widget bubbling
  -- contract without exposing invariant scheduling/scaling operations as
  -- subclass hooks. Counters are optional and remain caller-owned.
  function create_root_endpoint_probe
    (layout_invalidation_counter : access Natural := null;
     paint_invalidation_counter  : access Natural := null;
     scale_observation_counter   : access Natural := null;
     temporal_request_counter    : access Natural := null;
     temporal_admission          : Boolean := False;
     paint_timestamp_samples     : Time_Sample_Array_Access := null;
     paint_timestamp_count       : access Natural := null;
     scales                      : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;
     theme                       : Guiyom.Theme.Definition :=
       Guiyom.Theme.default_definition;
     layout_callback : Root_Layout_Callback := null)
     return Guiyom.Widget.Widget_Access;

  procedure dispatch_captured_pointer_repeat_tick_for_test
    (self : not null Guiyom.Widget.Widget_Access);

  procedure fail_next_root_layout_invalidation_for_test
    (self : Guiyom.Widget.Widget_Access;
     constraint_failure : Boolean := False);

  procedure fail_next_root_scale_observation_for_test
    (self : Guiyom.Widget.Widget_Access);

  procedure set_root_scales_for_test
    (self   : Guiyom.Widget.Widget_Access;
     scales : Guiyom.Scale_Set);

  procedure set_root_theme_for_test
    (self  : Guiyom.Widget.Widget_Access;
     theme : Guiyom.Theme.Definition);

  procedure detach_root_probe_from_scroll_on_layout_for_test
    (self    : Guiyom.Widget.Widget_Access;
     context : not null Guiyom.Widget.Scroll.Context_Access);

  procedure request_focus_via_root_for_test
    (self   : not null Guiyom.Widget.Widget_Access;
     target : Guiyom.Widget.Widget_Access);

  procedure prepare_root_probe_focus_for_test
    (self       : not null Guiyom.Widget.Widget_Access;
     target     : Guiyom.Widget.Widget_Access;
     transition : in out Guiyom.Widget.Focus_Transition);

  procedure request_root_probe_focus_for_test
    (self           : not null Guiyom.Widget.Widget_Access;
     target         : Guiyom.Widget.Widget_Access;
     show_indicator : Boolean := True);

  -- Direct coverage of the parent-private pure geometry helper.
  procedure item_surface_for_test
    (width, height : Guiyom.Extent; metrics : Guiyom.Theme.Metrics;
     bounds : out Guiyom.Rect; radius : out Guiyom.Extent);

  function expand_focus_rectangle_for_test
    (target : Guiyom.Rect;
     offset : Guiyom.Extent) return Guiyom.Rect;

  function focus_revision_for_test (self : in out Guiyom.Widget.Object'class)
  return Interfaces.Unsigned_64;

  procedure set_focus_revision_for_test
    (self  : in out Guiyom.Widget.Object'class;
     value : Interfaces.Unsigned_64);

  procedure set_focus_visible_for_test
    (self  : in out Guiyom.Widget.Object'class;
     state : Boolean);

  procedure initialize_lock_boundary_for_test
    (self : in out Guiyom.Widget.Object'class);

  procedure begin_boundary_acquire_for_test
    (self  : in out Guiyom.Widget.Object'class;
     lease : in out Guiyom.Widget.Boundary_Lease);

  function layout_revision_for_test
    (self : in out Guiyom.Widget.Object'class) return Interfaces.Unsigned_64;
  procedure set_layout_revision_for_test
    (self : in out Guiyom.Widget.Object'class; value : Interfaces.Unsigned_64);

  -- Reads only the atomic owner of the pinned effective boundary.
  -- Exact local root boundary, unlike the cached ancestor boundary query.
  function local_boundary_owned_by_current_task_for_test
    (self : Guiyom.Widget.Object'class) return Boolean;

  function boundary_owned_by_current_task_for_test
    (self : Guiyom.Widget.Object'class) return Boolean;

  function try_acquire_for_test (self : in out Guiyom.Widget.Object'class)
  return Boolean;

  procedure try_complete_boundary_acquire_for_test
    (self        : in out Guiyom.Widget.Object'class;
     lease       : in out Guiyom.Widget.Boundary_Lease;
     committed   : out Boolean;
     fail_commit : Boolean := False);

  procedure abort_boundary_acquire_for_test
    (lease : in out Guiyom.Widget.Boundary_Lease);

  function lease_state_for_test (lease : Guiyom.Widget.Boundary_Lease)
    return Guiyom.Protocol.Locking.Lease_State;

  function lease_is_empty_for_test (lease : Guiyom.Widget.Boundary_Lease)
    return Boolean;

  function lease_target_for_test (lease : Guiyom.Widget.Boundary_Lease)
     return Guiyom.Widget.Widget_Access;

  function boundary_lease_pin_count_for_test
    (self : in out Guiyom.Widget.Object'class) return Natural;

  function boundary_publication_count_for_test
    (self : in out Guiyom.Widget.Object'class) return Natural;

  procedure exercise_boundary_address_reuse_for_test
    (first_generation  : out Interfaces.Unsigned_64;
     second_generation : out Interfaces.Unsigned_64;
     first_reclaimed   : out Boolean;
     second_reclaimed  : out Boolean);

  procedure set_pointer_epoch_while_idle_for_test
    (self : in out Guiyom.Widget.Object'class; value : Interfaces.Unsigned_64);

  function active_reference_count_for_test
    (self : in out Guiyom.Widget.Object'class) return Natural;

  function tooltip_text_for_test
    (self : in out Guiyom.Widget.Object'class) return String;

  function has_tooltip_storage_for_test
    (self : in out Guiyom.Widget.Object'class) return Boolean;

  function tooltip_storage_address_for_test
    (self : in out Guiyom.Widget.Object'class) return System.Address;

  procedure set_tooltip_text_allocation_failure_for_test
    (self : in out Guiyom.Widget.Object'class;
     text : String);

  -- Runs the exact production measurement phase that follows a successful
  -- retain_live.  The caller owns and later releases that retain.
  procedure measure_retained_for_test
    (self        : in out Guiyom.Widget.Object'class;
     constraints : Guiyom.Measure_Constraints);

  function create_waiter_replacement_probe
    (parent : Guiyom.Widget.Widget_Access;
     replacement : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter) return Guiyom.Widget.Widget_Access;
  procedure complete_waiter_probe_for_test (self : in out Guiyom.Widget.Object'Class);
  procedure set_destroy_waiter_for_test
    (self : in out Guiyom.Widget.Object'Class; waiter : Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter);
  function registered_destroy_waiter_for_test
    (self : in out Guiyom.Widget.Object'Class) return Guiyom.Protocol.Window_Lifecycle.Cleanup_Waiter;

  function claim_finalizer_for_test (self : in out Guiyom.Widget.Object'Class) return Boolean;
  procedure release_finalizer_for_test (self : in out Guiyom.Widget.Object'Class);

  -- Opens logical teardown admission without advancing resource cleanup.
  -- This creates the deterministic retain-before-Destroying interleaving used
  -- by measurement admission tests.
  procedure begin_finalization_for_test
    (self : in out Guiyom.Widget.Object'class);

  procedure corrupt_cached_boundary_generation_for_test
    (self             : in out Guiyom.Widget.Object'class;
     saved_generation : out Interfaces.Unsigned_64);

  procedure restore_cached_boundary_generation_for_test
    (self             : in out Guiyom.Widget.Object'class;
     saved_generation : Interfaces.Unsigned_64);

  procedure set_gc_owner_address_for_test
    (self  : in out Guiyom.Widget.Object'class;
     owner : System.Address);

  function gc_owner_address_for_test
    (self : in out Guiyom.Widget.Object'class) return System.Address;

  procedure fail_next_boundary_publication_for_test
    (self : in out Guiyom.Widget.Object'class);

  -- White-box probe only: changes the parent reference without changing the
  -- cached LCBS target.  Tests use this briefly to detect parent-chain lookup.
  procedure set_parent_reference_only_for_test
    (self   : in out Guiyom.Widget.Object'class;
     parent : Guiyom.Widget.Widget_Access);

  procedure set_captured_widget_for_test
    (self  : in out Guiyom.Widget.Object'class;
     child : Guiyom.Widget.Widget_Access);

  function has_captured_widget_for_test
    (self : in out Guiyom.Widget.Object'class) return Boolean;

  function child_count_for_test (self : in out Guiyom.Widget.Object'class)
  return Natural;

  -- Returns one live-reference retain for the indexed direct child. The caller
  -- must release a non-null result with Guiyom.Widget.release_live.
  function retain_child_for_test
    (self  : in out Guiyom.Widget.Object'class;
     index : Positive) return Guiyom.Widget.Widget_Access;

  function has_child_for_test
    (self  : in out Guiyom.Widget.Object'class;
     child : Guiyom.Widget.Widget_Access) return Boolean;

  procedure set_pending_listener_reclaim_for_test
    (self  : in out Guiyom.Widget.Object'class;
     state : Boolean);

  function listener_dispatch_depth_limit_for_test return Positive;

end Guiyom.Widget.Tester;
