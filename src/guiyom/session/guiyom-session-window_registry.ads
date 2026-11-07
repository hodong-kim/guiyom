-- ============================================================================
-- guiyom-session-window_registry.ads
-- Copyright (c) 2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Snapshot;
with Guiyom.Text_Input;
with Interfaces;

private package Guiyom.Session.Window_Registry is
  -- Decodes the slot component of a generation-bearing Window identity.
  -- Zero means invalid/null/out of range. Keep identity representation knowledge
  -- inside Window_Registry rather than duplicating bit layout in Session users.
  function identity_index
    (identity : Guiyom.Window_Identity) return Optional_Window_Registry_Index;

  function identity_generation
    (identity : Guiyom.Window_Identity) return Interfaces.Unsigned_32;

  function make_identity
    (index      : Window_Registry_Index;
     generation : Interfaces.Unsigned_32) return Guiyom.Window_Identity;

  type Finalize_Preflight_Result is
    (Finalize_Ready,
     Finalize_Retryable_Blocker,
     Finalize_Fatal_Blocker);

  -- Terminal native admission is distinct from unknown ownership. Cleanup
  -- remains admitted; Stopped is published only after the complete Display
  -- preparation/storage/channel transaction succeeds. Transition callers own
  -- DR; helpers briefly acquire R in the normative DR -> R order.
  procedure begin_native_stop (self : in out Context);
  procedure complete_native_stop (self : in out Context);
  function native_stop_started (self : in out Context) return Boolean;
  function native_stop_completed (self : in out Context) return Boolean;

  procedure initialize (self : in out Context);
  procedure begin_construction
    (self     : in out Context;
     identity : out Guiyom.Window_Identity);
  procedure attach_object
    (self      : in out Context;
     identity  : Guiyom.Window_Identity;
     object    : Guiyom.Widget.Widget_Access;
     callbacks : Window_Callbacks);
  procedure commit_construction
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access);
  -- Registry-only fatal ownership record. No callback, release, wake, DR or WF.
  procedure quarantine_construction
    (self : in out Context; identity : Guiyom.Window_Identity;
     object : Guiyom.Widget.Widget_Access);

  procedure abort_construction
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access);
  procedure acquire_call
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease);
  function try_acquire_dispatch
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : out Guiyom.Widget.Widget_Access;
     lease    : out Window_Call_Lease)
  return Boolean;
  -- Mandatory logical settlement may outlive native input admission, never
  -- Registry/Widget lifetime admission or quarantine.
  function try_acquire_terminal_settlement
    (self : in out Context; identity : Guiyom.Window_Identity;
     object : out Guiyom.Widget.Widget_Access; lease : out Window_Call_Lease)
  return Boolean;
  procedure release_call (lease : in out Window_Call_Lease);
  procedure notify_cleanup_progress
    (owner : System.Address; identity : Guiyom.Window_Identity;
     claim_id : Interfaces.Unsigned_64);

  procedure validate_lease
    (lease  : Window_Call_Lease;
     object : Guiyom.Widget.Widget_Access);
  function listener_dispatch_allowed
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access)
  return Boolean;
  procedure retire
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     already_retiring_ok : Boolean := False);
  procedure register_z
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access);
  procedure unregister_z
    (self     : in out Context;
     identity : Guiyom.Window_Identity;
     object   : Guiyom.Widget.Widget_Access);
  procedure register_modal
    (self          : in out Context;
     identity      : Guiyom.Window_Identity;
     object        : Guiyom.Widget.Widget_Access;
     modal         : Boolean);
  procedure commit_window_visibility
    (self : in out Context;
     identity : Guiyom.Window_Identity;
     object : Guiyom.Widget.Widget_Access;
     visible : Boolean;
     result : in out Guiyom.Session_Internals.Window_Visibility_Commit;
     retire_input : access procedure (token : Guiyom.Widget.Lock_Token) := null);

  procedure clear_modal
    (self     : in out Context;
     identity : Guiyom.Window_Identity);
  procedure ensure_terminal_destroy
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Protocol.Window_Control.Control_Revision);
  procedure retry_pending_terminal_destroys (self : in out Context);
  -- Caller must hold display_recovery_mutex.  This variant preserves the
  -- approved DR -> Display Resource Pool lock order during reconnect, where
  -- process_recovery_tick already owns the recovery boundary.
  procedure preload_replacement_retirement_watermarks_locked
    (self    : in out Context;
     display : in out Guiyom.Display.Context'class);

  -- Acquires display_recovery_mutex for callers outside a recovery boundary.
  procedure preload_replacement_retirement_watermarks
    (self    : in out Context;
     display : in out Guiyom.Display.Context'class);
  procedure repair_deferred_schedules (self : in out Context);
  procedure drain_deferred_if_idle (self : in out Context);
  procedure retry_retiring_entries (self : in out Context);
  procedure process_maintenance
    (self           : in out Context;
     max_work       : Natural;
     processed      : out Natural;
     durable_progress : out Boolean;
     work_remaining : out Boolean);
  function maintenance_work_count (self : in out Context) return Natural;
  function maintenance_rearm_required (self : in out Context) return Boolean;
  procedure require_quiescent (self : in out Context);
  procedure begin_finalize_preflight
    (self   : in out Context;
     result : out Finalize_Preflight_Result);
  procedure begin_initialization_rollback
    (self   : in out Context;
     result : out Finalize_Preflight_Result);
  procedure rollback_finalize_preflight (self : in out Context);
  procedure quarantine (self : in out Context);
  procedure wait_for_terminal_authority_operations (self : in out Context);
  procedure publish_z_stop_gate
    (self                   : in out Context;
     force                  : Boolean;
     published              : out Boolean;
     active_snapshot_exists : out Boolean);
  procedure complete_finalize (self : in out Context);
  procedure build_recovery_snapshot
    (self     : in out Context;
     snapshot : in out Guiyom.Snapshot.System_Snapshot);
  procedure route_native_event
    (self : in out Context;
     ev   : access Guiyom.Events.Event);
  -- Session has already admitted the exact immutable creation observation.
  -- No Display lookup or lease survives into Widget callback routing.
  procedure route_admitted_creation
    (self : in out Context; ev : access Guiyom.Events.Event;
     identity : Guiyom.Window_Identity);
  function route_native_text_commit
    (self      : in out Context;
     identity  : Guiyom.Window_Identity;
     text      : String) return Boolean;
  function capture_native_text_target
    (self              : in out Context;
     identity          : Guiyom.Window_Identity;
     target_generation : out Guiyom.Display.Native_Text_Target_Token;
     snapshot          : out Guiyom.Text_Input.Snapshot) return Guiyom.Text_Input.Status;
  function route_native_text_transaction
    (self              : in out Context;
     identity          : Guiyom.Window_Identity;
     target_generation : Guiyom.Display.Native_Text_Target_Token;
     transaction       : Guiyom.Text_Input.Transaction) return Guiyom.Text_Input.Status;
  procedure dispatch_temporal_target
    (self     : in out Context;
     identity : Guiyom.Window_Identity);
  procedure dispatch_visual_target
    (self : in out Context; identity : Guiyom.Window_Identity;
     credit : not null access Boolean; blocking_closed : Boolean);

  procedure dispatch_z_snapshot
    (self : in out Context;
     ev   : access Guiyom.Events.Event);
  procedure clear_typography_bindings (self : in out Context);
end Guiyom.Session.Window_Registry;
