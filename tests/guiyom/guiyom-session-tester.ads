with Guiyom.Display_Channels;
-- ============================================================================
-- guiyom-session-tester.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Display_Commands;
with Guiyom.Display_Commands.Channel.Transfer_Tester;
with Guiyom.Renderer_Factory;
with Guiyom.Renderer;
with Guiyom.Render_Commands;
with Guiyom.Protocol.Clipboard;
with Interfaces;
with Guiyom.Display;
with Guiyom.Events;
with Guiyom.Protocol.Window_Lifecycle;
with Guiyom.Protocol.Window_Control;
with Guiyom.Widget.Window;
with Guiyom.Session_Internals;

package Guiyom.Session.Tester is

  procedure fail_next_ordinary_session_wakeup_for_test (self : in out Context);
  function ordinary_session_wakeup_fault_pending_for_test (self : Context) return Boolean;
  procedure wake_ordinary_presentation_for_test (self : in out Context);
  function signal_control_checked_for_test (self : in out Context) return Clair.Status.Code;

  function ordinary_quarantine_borrow_survives_scope_for_test return Boolean;
  function ordinary_presentation_snapshot_for_test (self : Context)
    return Guiyom.Display_Channels.Presentation_Snapshot;

  -- Exclusive setup for fixtures publishing a never-initialized Session.
  procedure prepare_diagnostics_for_test (self : in out Context);
  -- Same test executor owns Session event opportunities; finalization excluded.
  function last_state_sequence_for_test (self : Context)
    return Interfaces.Unsigned_64;


  -- Isolated fail-stop probe only; held until process exit.
  procedure lock_window_finalize_for_test (self : in out Context);

  procedure lock_display_recovery_for_test (self : in out Context);
  procedure unlock_display_recovery_for_test (self : in out Context);

  -- Test-only ingress forwards to the actual private Session owner routines.
  procedure submit_render_for_test
    (self : in out Context; job : in out Guiyom.Renderer.Render_Job;
     submitted : out Boolean);
  procedure cancel_deferred_render_for_test
    (self : in out Context; handle : Guiyom.Window_Handle);

  -- Exclusive fixture producer; no visual dispatch or concurrent lifecycle.
  -- Seeds only the current empty writable slot, never publishes its resources.
  procedure seed_renderer_write_batch_for_test
    (self : in out Context; batch : in out Guiyom.Render_Commands.Batch);

  -- Exposes session internals for white-box tests.
  -- This package is not used by production code.

  type Window_Registry_Entry_Snapshot is record
    generation_matches      : Boolean := False;
    state                   : Guiyom.Protocol.Window_Lifecycle.Registry_State :=
      Guiyom.Protocol.Window_Lifecycle.Empty;
    active_call_count       : Natural := 0;
    object_present          : Boolean := False;
    construction_owner_active : Boolean := False;
    construction_retain_owned : Boolean := False;
    cleanup_failed : Boolean := False;
    cleanup_quarantined : Boolean := False;
    cleanup_in_progress     : Boolean := False;
    cleanup_work_queued     : Boolean := False;
    cleanup_waiting : Boolean := False;
    cleanup_claim_id : Interfaces.Unsigned_64 := 0;
    cleanup_progress_notified : Boolean := False;
    retirement_retain_owned : Boolean := False;
    cleanup_phase           : Guiyom.Protocol.Window_Lifecycle.Cleanup_Phase :=
      Guiyom.Protocol.Window_Lifecycle.Destroy_Not_Started;
    cleanup_disposition     :
      Guiyom.Protocol.Window_Lifecycle.Cleanup_Disposition :=
        Guiyom.Protocol.Window_Lifecycle.Direct_Reclaim;
    deferred_schedule_published : Boolean := False;
    final_release_state     :
      Guiyom.Protocol.Window_Lifecycle.Pending_Release_State :=
        Guiyom.Protocol.Window_Lifecycle.No_Release;
  end record;

  -- Isolated fixture: identifies the sole nonempty/nonexhausted entry under
  -- the real Registry mutex. False returns null, never a guessed slot.
  function query_sole_window_identity_for_test
    (self : in out Context; identity : out Guiyom.Window_Identity)
    return Boolean;

  procedure capture_window_registry_entry_for_test
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     snapshot : out Window_Registry_Entry_Snapshot);

  type Initial_About_Observer is access procedure
    (owner : Guiyom.Widget.Widget_Access; identity : Guiyom.Window_Identity);
  -- No concurrent constructor or setter. Borrowed owner is usable only during
  -- provider callbacks nested in that exact constructor, never after failure.
  procedure set_initial_about_observer_for_test
    (self : in out Context; observer : Initial_About_Observer);

  type Display_Startup_Hook is access procedure
    (display : in out Guiyom.Display.Context'class);

  procedure pause_window_construction_after_admission (self : in out Context);
  function wait_for_window_construction_pause
    (self : Context; timeout_secs : Duration := 1.0) return Boolean;
  procedure resume_window_construction_after_admission (self : in out Context);

  procedure set_display_startup_hook
    (self : in out Context;
     hook : Display_Startup_Hook);

  procedure fail_next_display_recovery_task_allocation (self : in out Context);

  procedure fail_next_display_recovery_task_start (self : in out Context);

  procedure pause_display_finalization (self : in out Context);

  function wait_for_display_finalization_pause
    (self         : Context;
     timeout_secs : Duration := 1.0) return Boolean;

  procedure resume_display_finalization (self : in out Context);

  procedure pause_recovery_before_snapshot_publish (self : in out Context);

  function wait_for_recovery_snapshot_publish_pause
    (self         : in out Context;
     timeout_secs : Duration := 1.0) return Boolean;

  procedure resume_recovery_snapshot_publish (self : in out Context);

  function wait_for_display_finalization_request
    (self         : in out Context;
     timeout_secs : Duration := 1.0) return Boolean;

  -- The fixture owns this override and restores it before Window retirement.
  -- Install/restore require quiescent Window calls and serialize with recovery.
  type Snapshot_Callback_Override is limited private;
  procedure replace_snapshot_callback_for_test
    (self : aliased in out Context;
     identity : Guiyom.Window_Identity;
     replacement : not null Guiyom.Session_Internals.Window_Snapshot_Callback;
     saved : in out Snapshot_Callback_Override);
  procedure restore_snapshot_callback_for_test
    (saved : in out Snapshot_Callback_Override);

  procedure fail_next_control_wakeup_for_test (self : in out Context);
  procedure saturate_next_creation_for_test (self : in out Context);
  procedure fill_control_staging_for_test (self : in out Context);
  -- Existing owner ingress; seed actual inert commands for stopped native drain.
  procedure queue_cleanup_commands_for_test
    (self : in out Context; count : Positive; stopped : Boolean := True);
  subtype Control_Pressure_Observation is
    Guiyom.Display_Commands.Channel.Transfer_Tester.Control_Pressure_Observation;

  -- Only while this fixture explicitly owns the paused original Consumer;
  -- no concurrent Session execution/finalization. control_mutex serializes
  -- Producer only and does not itself make Consumer cursor inspection safe.
  function observe_control_pressure_for_test (self : in out Context)
    return Control_Pressure_Observation;

  function control_channel_is_empty_and_balanced_for_test
    (self : in out Context) return Boolean;

  -- Test witness only: call after the concrete Display's Consumer task has
  -- entered a deterministic pause gate. Never inspect its endpoint while it
  -- may be mutating active_token/read_cursor.
  function control_channel_has_ready_and_staged_for_test
    (self : in out Context) return Boolean;

  -- Only after the original native consumer has completed event-loop
  -- cleanup, before Session admits replacement. Observe its capacity edge
  -- without consuming it; saturated producer staging remains owned.
  function control_channel_has_returned_capacity_for_test
    (self : in out Context) return Boolean;

  procedure fail_next_snapshot_recovery_publish (self : in out Context);

  function display_recovery_transition_is_active (self : Context)
  return Boolean;

  function snapshot_recovery_publish_attempt_count (self : Context)
  return Natural;

  function snapshot_recovery_publish_success_count (self : Context)
  return Natural;

  function snapshot_recovery_is_pending (self : Context) return Boolean;

  -- Observe source authority at the existing Session recovery boundary.
  function native_source_invalidated_for_test (self : Context) return Boolean;

  procedure invalidate_control_producer (self : in out Context);

  procedure publish_control_commands_for_test (self : in out Context);

  procedure drain_control_commands_for_test (self : in out Context);

  procedure seed_blocked_control_publication_for_test (self : in out Context);

  procedure trigger_control_saturation_snapshot_for_test
    (self : in out Context);

  function control_publication_is_pending_for_test
    (self : Context) return Boolean;

  procedure take_control_command_for_test
    (self    : in out Context;
     command : out Guiyom.Display_Commands.Command_Access;
     found   : out Boolean);

  function can_acquire_control_mutex
    (self         : in out Context;
     timeout_secs : Duration := 0.05) return Boolean;

  procedure fail_command_channel_wakeup_creation_once (self : in out Context);

  function owns_default_runtime_for_test (self : Context) return Boolean;

  function runtime_lease_is_active_for_test (self : Context) return Boolean;

  -- Borrows the exact active Session Runtime's already-acquired factory.
  -- Test owner must prevent concurrent Session/Runtime finalization and
  -- destroy every factory-created renderer before releasing that Session.
  -- Does not acquire another Runtime, profile, provider or worker.
  function get_renderer_factory_for_test (self : Context)
  return Guiyom.Renderer_Factory.Factory_Access;

  function renderer_worker_start_count (self : Context) return Natural;

  function renderer_worker_stop_count (self : Context) return Natural;

  -- Dispatch exactly one real Window temporal callback through Registry lease
  -- admission; unlike event-queue pumping, this does not consume visual work.
  procedure dispatch_window_temporal_for_test
    (self : in out Context; identity : Guiyom.Window_Identity);

  function request_window_temporal_opportunity_for_test
    (self     : in out Context;
     identity : Guiyom.Window_Identity) return Boolean;

  function request_window_visual_opportunity_for_test
    (self     : in out Context;
     identity : Guiyom.Window_Identity) return Boolean;

  function request_window_temporal_deadline_for_test
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     offset   : Duration) return Boolean;

  function same_window_registry_slot_for_test
    (left  : Guiyom.Window_Identity;
     right : Guiyom.Window_Identity) return Boolean;

  function window_temporal_pending_for_test
    (self : in out Context) return Boolean;

  function window_visual_pending_for_test
    (self : in out Context) return Boolean;

  function window_targeted_pending_count_for_test
    (self : in out Context) return Natural;

  function make_window_identity_for_test
    (slot       : Positive;
     generation : Positive := 1) return Guiyom.Window_Identity;

  function window_identity_slot_for_test
    (identity : Guiyom.Window_Identity) return Natural;

  function schedule_window_temporal_mailbox_for_test
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     offset   : Duration) return Boolean;

  procedure take_window_temporal_mailbox_due_for_test
    (self     : in out Context;
     now      : Duration;
     identity : out Guiyom.Window_Identity;
     found    : out Boolean);

  function window_temporal_deadline_count_for_test
    (self : in out Context) return Natural;

  -- Sole-producer capacity fixture only, with all prior submits returned and
  -- no concurrent setters/native dispatch/lifecycle changes. Sequential owner
  -- observations, not a universal atomic idle snapshot. Ignores FIFO size.
  function capacity_probe_quiet_for_test (self : in out Context) return Boolean;

  -- Strict mode proves actual initial emptiness by ordinary dequeue. Finding
  -- an item consumes one item then raises before fill: destructive on failure,
  -- so the isolated probe must fail-stop, not continue to an acceptance claim.
  procedure saturate_event_queue_for_test
    (self      : in out Context;
     filler    : Guiyom.Events.Event;
     saturated : out Boolean;
     require_empty : Boolean := False);

  procedure enqueue_raw_event_for_test
    (self    : in out Context;
     event   : Guiyom.Events.Event;
     success : out Boolean);

  procedure enqueue_delivered_event_for_test
    (self : in out Context; event : Guiyom.Events.Event;
     delivery : out Guiyom.Events.Queue.Delivery_Id);
  function event_delivery_completed_for_test
    (self : in out Context; delivery : Guiyom.Events.Queue.Delivery_Id)
    return Boolean;

  procedure occupy_lifecycle_reservation_for_test (self : in out Context);

  procedure dequeue_raw_event_for_test
    (self  : in out Context;
     event : out Guiyom.Events.Event;
     found : out Boolean);

  function latest_event_sequence_for_test (self : Context)
  return Interfaces.Unsigned_64;

  function display_recovery_is_active (self : in out Context) return Boolean;

  function has_live_display_recovery_task (self : in out Context)
  return Boolean;

  -- Observe retained producer completion without pumping Session delivery.
  function wait_for_clipboard_completion_for_test
    (self : in out Context;
     request : Guiyom.Protocol.Clipboard.Request_Id;
     timeout : Duration := 5.0) return Boolean;

  procedure set_clipboard_next_request_for_test
    (self  : in out Context;
     value : Interfaces.Unsigned_64);

  function display_recovery_task_start_count (self : in out Context)
  return Natural;

  function display_recovery_attempt_count (self : in out Context)
  return Natural;

  function display_recovery_timeout_count_for_test (self : in out Context)
  return Natural;

  -- Requires quiescent finalization/replacement. The task's stop rendezvous
  -- is deliberately outside display_recovery_mutex to avoid lock inversion.
  procedure terminate_display_recovery_task (self : in out Context);

  procedure fail_display_creation_after_channels_once (self : in out Context);

  function drain_request_focus_count (self : in out Context) return Natural;

  function drain_snapshot_recovery_z_order_is_sequential (self : in out Context)
  return Boolean;

  function drain_snapshot_recovery_matches_two_window_order
    (self   : in out Context;
     bottom : Guiyom.Widget.Window.Handle;
     top    : Guiyom.Widget.Window.Handle)
  return Boolean;

  function z_order_is_valid (self : in out Context) return Boolean;

  function z_order_window_count (self : in out Context) return Natural;

  function z_order_top_is
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle) return Boolean;

  function z_order_bottom_is
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle) return Boolean;

  function z_order_contains
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle) return Boolean;

  procedure register_window_again_for_test
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle);

  procedure unregister_window_for_test
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle);

  procedure lock_z_order_for_test (self : in out Context);

  procedure unlock_z_order_for_test (self : in out Context);

  procedure destroy_before_next_z_order_dispatch
    (self : in out Context;
     win  : Guiyom.Widget.Window.Handle);

  function deferred_window_reclaim_count (self : Context) return Natural;

  function completed_window_reclaim_count (self : Context) return Natural;

  procedure clear_z_order_for_test (self : in out Context);

  -- Quiescent, explicitly pumped GC fixtures only. These snapshots are work
  -- ownership witnesses; they must never race an active drain.
  type GC_Batch_Snapshot is record
    pending_count, processing_count : Natural := 0;
    current_target : Guiyom.Widget.Widget_Access := null;
    current_consumed, drain_active, faulted : Boolean := False;
  end record;
  procedure capture_widget_gc_batch_for_test
    (self : in out Context; snapshot : out GC_Batch_Snapshot);

  type GC_Fault_Receipt is limited private;
  procedure capture_widget_gc_fault_for_test
    (self : in out Context;
     target : not null Guiyom.Widget.Widget_Access;
     receipt : in out GC_Fault_Receipt);
  -- Clears only the exact test-created pre-append fault. It retains current,
  -- its queued flag, its one reclaim hold, and the untouched processing tail.
  procedure recover_widget_gc_fault_for_test
    (self : in out Context; receipt : in out GC_Fault_Receipt);

  type GC_Enqueue_Failure is
    (No_GC_Enqueue_Failure, Before_GC_Append, After_GC_Transfer);
  procedure set_gc_enqueue_failure_for_test
    (self : in out Context; failure : GC_Enqueue_Failure);

  procedure process_widget_gc_for_test (self : in out Context);

  function pending_widget_gc_count (self : in out Context) return Natural;

  function pending_terminal_destroy_count (self : in out Context)
  return Natural;

  procedure seed_pending_terminal_destroy_for_test
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision);

  procedure retry_pending_terminal_destroys_for_test (self : in out Context);

  function control_ingress_is_open_for_test (self : Context) return Boolean;

  procedure set_control_ingress_open_for_test
    (self : in out Context;
     state : Boolean);

  procedure fill_pending_terminal_destroy_table_for_test (self : in out Context)
  ;

  procedure clear_pending_terminal_destroys_for_test (self : in out Context);

  function get_display_for_test (self : in out Context)
  return access Guiyom.Display.Context'class;

  -- Observe the exact Display-storage detachment without borrowing an
  -- instance across a concurrent recovery transaction.
  function display_instance_is_absent_for_test
    (self : in out Context) return Boolean;

  procedure process_event_queue_opportunity_for_test (self : in out Context);

  -- Exact existing admission path without advancing the host recovery tick.
  procedure process_system_error_for_test (self : in out Context);

  procedure pause_next_cleanup_wait_for_test (self : in out Context);
  function wait_for_cleanup_wait_pause_for_test (self : Context; timeout_secs : Duration := 1.0) return Boolean;
  procedure resume_cleanup_wait_for_test (self : in out Context);
  function cleanup_rearm_required_for_test (self : in out Context) return Boolean;
  procedure notify_cleanup_progress_for_test
    (self : in out Context; identity : Guiyom.Window_Identity; claim_id : Interfaces.Unsigned_64);
  procedure process_maintenance_opportunity_for_test (self : in out Context);

  function blocking_credit_generation_order_for_test (self : in out Context) return Boolean;

  type Blocking_Work_After_Settle_Hook is access procedure;
  procedure set_blocking_work_after_settle_hook_for_test
    (self : in out Context; hook : Blocking_Work_After_Settle_Hook);
  procedure blocking_credit_counts_for_test
    (self : in out Context; outstanding, reserved, frames, waiting : out Natural);
  function window_credit_is_reserved_for_test
    (self : in out Context; identity : Guiyom.Window_Identity) return Boolean;
  procedure claim_window_credit_for_test
    (self : in out Context; identity : Guiyom.Window_Identity;
     credit : not null access Boolean; blocking_closed : out Boolean);
  procedure return_window_credit_for_test
    (self : in out Context; credit : not null access Boolean);
  procedure close_blocking_admission_for_test (self : in out Context);
  function blocking_completed_count_for_test (self : in out Context) return Natural;
  function blocking_failure_pending_for_test (self : in out Context) return Boolean;
  procedure set_finalize_retryable_pause_for_test (self : in out Context; paused : Boolean);
  function finalize_retryable_is_paused_for_test (self : Context) return Boolean;
  function blocking_credit_index_for_test (identity : Guiyom.Window_Identity) return Natural;

  function blocking_work_is_idle_for_test (self : in out Context)
  return Boolean;

  function blocking_work_outstanding_for_test (self : in out Context) return Natural;

  function blocking_work_is_accepting_for_test (self : in out Context)
  return Boolean;

  -- Private executor fixture: failed cancellation must retain the exact item.
  -- Returns that test-owned allocation for explicit fixture repair/disposal;
  -- this is not a production quarantine-retry operation.
  procedure probe_blocking_cleanup_quarantine_for_test
    (item : in out Guiyom.Session_Internals.Blocking_Work_Item_Access;
     retained : out Boolean);

  function maintenance_wakeup_is_pending_for_test (self : in out Context)
  return Boolean;

  function last_maintenance_processed_for_test (self : Context) return Natural;

  procedure set_maintenance_operation_active_for_test
    (self   : in out Context;
     active : Boolean);

  procedure set_terminal_authority_operation_active_for_test
    (self   : in out Context;
     active : Boolean);

  procedure fail_next_maintenance_wakeup_for_test (self : in out Context);

  procedure request_maintenance_wakeup_for_test (self : in out Context);

  function session_is_closed_for_test (self : in out Context) return Boolean;

  -- Only a completed, exclusively owned Session may expose its embedded
  -- finalized channel ledger; no producer/consumer operation is performed.
  function finalized_control_storage_is_empty_for_test
    (self : in out Context) return Boolean;

  -- Read-only exact lifecycle observation under the existing finalization lock.
  function session_is_quarantined_for_test (self : in out Context) return Boolean;

  procedure set_active_z_dispatch_snapshot_count_for_test
    (self  : in out Context;
     count : Natural);

  procedure set_blocked_deferred_maintenance_for_test
    (self    : in out Context;
     blocked : Boolean);

  -- Exact existing Registry state, observed under its mutex only.
  function native_stopping_for_test (self : in out Context) return Boolean;
  function native_stopped_for_test (self : in out Context) return Boolean;

  function window_admission_is_open_for_test (self : in out Context)
  return Boolean;

  function release_outcome_unknown_blocks_quiescence_for_test
    (self : in out Context) return Boolean;

  function pending_widget_gc_occurrences_for_test
    (self : in out Context; target : Guiyom.Widget.Widget_Access) return Natural;

private
  type GC_Fault_Receipt is limited record
    session_address : System.Address := System.Null_Address;
    target : Guiyom.Widget.Widget_Access := null;
    generation : Interfaces.Unsigned_64 := 0;
    failure : Ada.Exceptions.Exception_Occurrence;
  end record;

  type Snapshot_Callback_Override is limited record
    owner : Context_Access := null;
    identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    original : Guiyom.Session_Internals.Window_Snapshot_Callback := null;
    replacement : Guiyom.Session_Internals.Window_Snapshot_Callback := null;
  end record;

end Guiyom.Session.Tester;
