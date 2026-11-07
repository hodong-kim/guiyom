-- ============================================================================
-- guiyom-display.ads
-- Copyright (c) 2021-2026 Hodong Kim <hodong@nimfsoft.com>
-- STRICTLY CONFIDENTIAL & PROPRIETARY
-- ============================================================================
with Guiyom.Render_Commands;
with System;
with Clair.IO;
with Guiyom.Renderer;
with Guiyom.Renderer_Factory;
with Guiyom.Events;
with Guiyom.Text_Input;
with Interfaces;
with System.Atomic_Operations.Modular_Arithmetic;
with Guiyom.Window_Control;
private with Guiyom.Protocol.Clipboard;
private with Guiyom.Display_Channels;
private with Guiyom.Raster_Allocation;

private with Guiyom.Protected_Storage;

package Guiyom.Display is

  -- A concrete backend reports a recoverable native connection/protocol/
  -- facility outage using this explicit external-failure identity.  Internal
  -- ownership and lifecycle violations must not be reclassified as outages.
  External_Failure : exception;

  -- Native-owner admission observation; storage outlives its exact Resource.
  type Admission_Flag is new Boolean with Atomic;
  type Admission_Flag_Access is access constant Admission_Flag;

  -- Independent native Window-control capabilities owned by the active EBRA
  -- Display instance. False is the default for every operation; a backend sets
  -- a bit only when it can issue that request truthfully. Unsupported public
  -- mutations are rejected before logical state changes.
  type Native_Window_Capabilities is record
    absolute_position_request              : Boolean := False;
    undecorated_creation                   : Boolean := False;
    non_activating_auxiliary_creation      : Boolean := False;
    ordinary_menu_creation                : Boolean := False;
    active_focus_request                   : Boolean := False;
    transient_relationship                 : Boolean := False;
    client_size_request       : Boolean := False;
    size_limits               : Boolean := False;
    resizable_control         : Boolean := False;
  end record;

  -- Returns whether this backend can faithfully admit the complete immutable
  -- creation policy. This is the single capability rule reused by LCBS admission,
  -- DCTR execution guards, and recovery.
  function supports_creation_policy
    (capabilities : Native_Window_Capabilities;
     policy       : Guiyom.Window_Creation_Policy) return Boolean;

  -- Synchronous native text ingress.  The Display backend copies/normalizes
  -- native text before this call; the Session callback resolves and retains
  -- the exact editor target immediately rather than queueing a generic Window
  -- event that could be retargeted by a later focus change. The caller must
  -- borrow the Display for the full call. Native shutdown quiesces these calls
  -- before reclaiming the source; an atomic Session source-identity check does
  -- not acquire lifetime or logical authority and does not wait for recovery.
  type Native_Text_Commit_Callback is access function
    (owner          : System.Address;
     source_display : System.Address;
     window_id      : Guiyom.Window_Handle;
     text           : String) return Boolean;

  -- Opaque synchronous routing token.  This is not part of the canonical
  -- text transaction model and has no meaning outside native exact-target
  -- ingress.  Zero is reserved for unavailable/stale authority.
  subtype Native_Text_Target_Token is Interfaces.Unsigned_64;
  NO_NATIVE_TEXT_TARGET_TOKEN : constant Native_Text_Target_Token := 0;

  type Native_Text_Target_Capture_Callback is access function
    (owner             : System.Address;
     source_display    : System.Address;
     window_id         : Guiyom.Window_Handle;
     target_generation : out Native_Text_Target_Token;
     snapshot          : out Guiyom.Text_Input.Snapshot) return Guiyom.Text_Input.Status;

  type Native_Text_Transaction_Callback is access function
    (owner             : System.Address;
     source_display    : System.Address;
     window_id         : Guiyom.Window_Handle;
     target_generation : Native_Text_Target_Token;
     transaction       : Guiyom.Text_Input.Transaction) return Guiyom.Text_Input.Status;

  type Window_Resource        is limited private;

  type Slot_Index is mod 2**32;

  type Resource_Lease is limited private;

  type Resource_Snapshot is record
    handle         : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    owner_identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    native_handle  : System.Address := System.NULL_ADDRESS;
    device_context : System.Address := System.NULL_ADDRESS;
    native_width   : Integer := 0;
    native_height  : Integer := 0;
    size_control_revision :
      Guiyom.Window_Control.Size_Control_Revision :=
        Guiyom.Window_Control.INITIAL_SIZE_CONTROL_REVISION;
  end record;

  type Exact_Handle_Retirement_Result is
    (Retired_Active,
     Retirement_Tombstone_Installed,
     Already_Retired,
     Conflicting_Generation,
     Invalid_Handle,
     Generation_Exhausted);

  type Resource_Frame_Snapshot is record
    pixels : System.Address := System.NULL_ADDRESS;
    width  : Integer        := 0;
    height : Integer        := 0;
    configuration : Guiyom.Window_Control.Surface_Configuration :=
      (others => <>);
    target_generation : Guiyom.Renderer.Render_Target_Generation :=
      Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;
    valid  : Boolean        := False;
  end record;

  type Context is abstract tagged limited private;

  procedure bind_native_text_commit_ingress
    (self     : in out Context'class;
     owner    : System.Address;
     callback : Native_Text_Commit_Callback);

  function submit_native_text_commit
    (self      : in out Context'class;
     window_id : Guiyom.Window_Handle;
     text      : String) return Boolean;

  procedure bind_native_text_transaction_ingress
    (self     : in out Context'class;
     capture  : Native_Text_Target_Capture_Callback;
     apply    : Native_Text_Transaction_Callback);

  function capture_native_text_target
    (self              : in out Context'class;
     window_id         : Guiyom.Window_Handle;
     target_generation : out Native_Text_Target_Token;
     snapshot          : out Guiyom.Text_Input.Snapshot) return Guiyom.Text_Input.Status;

  function submit_native_text_transaction
    (self              : in out Context'class;
     window_id         : Guiyom.Window_Handle;
     target_generation : Native_Text_Target_Token;
     transaction       : Guiyom.Text_Input.Transaction) return Guiyom.Text_Input.Status;

  type Terminal_Failure_Snapshot is record
    valid      : Boolean := False;
    pending    : Boolean := False;
    generation : Interfaces.Unsigned_64 := 0;
    code       : Integer := 0;
  end record;

  type Teardown_Diagnostic_Snapshot is record
    valid                   : Boolean := False;
    capture_failed          : Boolean := False;
    teardown_completed      : Boolean := False;
    teardown_had_failure    : Boolean := False;
    shutdown_attempt_count         : Natural := 0;
    shutdown_failure_count         : Natural := 0;
    initial_shutdown_failed        : Boolean := False;
    factory_shutdown_attempt_count : Natural := 0;
    factory_shutdown_failure_count : Natural := 0;
    native_cleanup_code            : Integer := 0;
    cleanup_operation_count : Natural := 0;
    flip_drain_result       : Integer := 0;
    restore_attempted       : Boolean := False;
    restore_succeeded       : Boolean := False;
    restore_result          : Integer := 0;
    unreleased_present      : Boolean := False;
  end record;

  type Release_Diagnostic_Snapshot is record
    capture_failed            : Boolean := False;
    backend_crash_count       : Natural := 0;
    callback_failure_count    : Natural := 0;
    notification_failure_count : Natural := 0;
    terminal_failure          : Terminal_Failure_Snapshot := (others => <>);
    teardown                  : Teardown_Diagnostic_Snapshot := (others => <>);
  end record;

  --! summary: Binds the renderer factory selected for this display instance.
  --! contract: factory must be non-null.
  --! contract: Rebinding to a different factory is rejected.
  --! ownership: The display instance borrows the factory while its Session
  --!   lease keeps the owning Rendering Profile acquired.
  procedure bind_renderer_factory
    (self    : in out Context'class;
     factory : Guiyom.Renderer_Factory.Factory_Access);

  function allocate_handle
    (self           : in out Context;
     owner_identity : Guiyom.Window_Identity) return Guiyom.Window_Handle;

  procedure invalidate_handle
    (self   : in out Context;
     handle : Guiyom.Window_Handle);

  procedure commit_present_buffer
    (self         : in out Context'class;
     handle       : Guiyom.Window_Handle;
     buffer_index : Guiyom.Frame_Index);

  --! Non-overridable framework startup entrypoint. It reopens common teardown
  --! ownership before dispatching to the backend hook so a failed/retried or
  --! repeated backend startup cannot inherit a completed prior shutdown epoch.
  procedure startup (self : in out Context'class);

  --! Backend-specific startup hook. Framework code calls `startup`, not this
  --! hook directly.
  procedure startup_backend (self : in out Context) is abstract;

  --! Non-overridable framework shutdown entrypoint. Backend subclasses supply
  --! `shutdown_backend`; Guiyom always finalizes the common Resource_Pool after
  --! the backend phase succeeds. Backends with thread-affine native teardown may
  --! invoke the private common phase from their backend task; this wrapper then
  --! observes the completed phase and does not repeat it.
  procedure shutdown (self : in out Context'class);

  --! Backend-specific shutdown hook. This operation must stop/join backend
  --! execution and release backend-owned native state, but must not publish final
  --! shutdown completion. The framework owns common resource-pool finalization.
  procedure shutdown_backend (self : in out Context) is abstract;

  --! Optional post-common hook used only for backend-local completion state and
  --! diagnostics. It runs after common Resource_Pool finalization has succeeded.
  procedure complete_shutdown (self : in out Context) is null;

  function get_native_window_capabilities (self : Context)
  return Native_Window_Capabilities;

  -- A pre-native typography policy/observation, not Surface configuration.
  -- Ready copies the backend's current logical text factor. A backend whose
  -- current policy is fixed one must explicitly override the query with one.
  -- No native Window, parent Surface, or default Scale_Set supplies authority.
  type Initial_Typography_Status is
    (Initial_Typography_Ready,
     Initial_Typography_Not_Ready,
     Initial_Typography_Query_Failed,
     Initial_Typography_Unsupported);

  type Initial_Typography_Observation
    (status : Initial_Typography_Status := Initial_Typography_Not_Ready)
  is record
    case status is
      when Initial_Typography_Ready =>
        text_scale_factor : Guiyom.Rational_Scale;
      when others =>
        null;
    end case;
  end record;

  -- The caller protects the exact Display lifetime for the whole query.
  -- Concrete owners synchronize their own mutable source. No Widget LCBS,
  -- provider work, native Window creation, or borrowed storage escapes here.
  function query_initial_typography (self : in out Context)
  return Initial_Typography_Observation;

  -- One-shot native observation.  Backends must return a fixed-size value and
  -- must not expose monitor/output objects or borrowed native storage.
  function query_usable_area
    (self : in out Context;
     x    : Guiyom.Coord;
     y    : Guiyom.Coord)
  return Guiyom.Usable_Area_Query_Result;

  -- Platform import boundary; no native resource or borrowed storage escapes.
  function import_x11_root_anchor
    (self : in out Context;
     root : Interfaces.Unsigned_32;
     rectangle : Guiyom.Physical_Rect) return Guiyom.Anchor_Import_Result;

  procedure apply_window_size_control
    (self          : in out Context;
     native_handle : System.Address;
     snapshot      :
       Guiyom.Window_Control.Size_Control_Snapshot);

  -- One exact physical Resource owns its native creation attempt. Pointer,
  -- Renderer and presentation configuration are not completion evidence.
  type Native_Creation_State is
    (Creation_Not_Attempted, Creation_Executing, Creation_Pending,
     Creation_Completed, Creation_Refused_Stale, Creation_Refused_Unsupported);
  type Native_Creation_Outcome is
    (Creation_Complete, Creation_Accepted_Pending,
     Creation_Stale, Creation_Unsupported);
  type Native_Creation_Attempt is record
    source_generation : Interfaces.Unsigned_64 := 0;
    handle : Guiyom.Window_Handle := Guiyom.NULL_WINDOW_HANDLE;
    serial : Interfaces.Unsigned_64 := 0;
  end record;
  type Native_Completion_Result is
    (Completion_Rejected, Completion_Duplicate, Completion_Committed);

  -- Common exact-attempt admission. Repeated commands/snapshots observe the
  -- existing disposition; only Not_Attempted can call the native primitive.
  function ensure_window_created
    (self                : in out Context'class;
     handle              : Guiyom.Window_Handle;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
    return Native_Creation_Outcome;

  -- Backend executor primitive; only the common entry issues its exact token.
  -- Completion is separate from mapping and presentation readiness.
  function create_window
    (self                : in out Context;
     attempt             : Native_Creation_Attempt;
     initial_client_size : Guiyom.Size;
     title               : String;
     policy              : Guiyom.Window_Creation_Policy :=
                             Guiyom.DEFAULT_WINDOW_CREATION_POLICY)
    return Native_Creation_Outcome is abstract;

  -- Requires the existing sole native executor and exact source lifetime;
  -- accepted-pending completion runs in a later opportunity of that executor.
  -- No generic foreign-thread callback or concurrent event flush is admitted.
  function complete_window_creation
    (self : in out Context'class; attempt : Native_Creation_Attempt)
    return Native_Completion_Result;
  function creation_state (lease : Resource_Lease)
    return Native_Creation_State;
  function native_admission_open (lease : Resource_Lease) return Boolean;
  function requires_qualified_input (lease : Resource_Lease) return Boolean;
  -- Post-Show admission is distinct from resource lifetime admission.
  function presentation_admitted
    (self : Context'class; lease : Resource_Lease;
     revision : Guiyom.Window_Control.Control_Revision) return Boolean;
  function supports_resource_creation
    (self : Context'class; lease : Resource_Lease;
     policy : Guiyom.Window_Creation_Policy) return Boolean;
  function admits_native_observation
    (self : Context'class; handle : Guiyom.Window_Handle) return Boolean;
  procedure request_creation_reconciliation
    (self : in out Context'class; lease : Resource_Lease);
  procedure take_creation_reconciliation
    (self : in out Context'class; requested : out Boolean);
  procedure admit_creation_observation
    (self : in out Context'class; event : Guiyom.Events.Event;
     identity : out Guiyom.Window_Identity; admitted : out Boolean);
  -- Caller supplies proven native retirement, never a pointer-clear inference.
  procedure invalidate_creation_incarnation
    (self : in out Context'class; lease : Resource_Lease);

  -- `No_Activate` constrains the native show operation itself: it must not
  -- request input focus or window-manager/application activation as a side effect.
  -- Stacking is a separate `restack_window` operation owned by the common command
  -- execution/recovery paths.
  procedure show_window
    (self            : in out Context;
     handle          : Guiyom.Window_Handle;
     is_modal        : Boolean := False;
     parent_handle   : Guiyom.Window_Handle
                         := Guiyom.NULL_WINDOW_HANDLE;
     activation_mode : Guiyom.Activation_Mode := Guiyom.Activate;
     input_revision : Guiyom.Window_Control.Control_Revision := 0)
  is abstract;

  -- Adjusts native stacking order only.
  -- This must not request input focus or window-manager activation. A native
  -- restack failure that is reported by the backend must propagate so the common
  -- command path cannot falsely acknowledge the newer control revision.
  procedure restack_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle) is abstract;

  procedure hide_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle) is null;

  procedure move_window
    (self   : in out Context;
     handle : Guiyom.Window_Handle;
     x      : Guiyom.Coord;
     y      : Guiyom.Coord);

  function place_anchor
    (self : in out Context; handle : Guiyom.Window_Handle;
     anchor : Guiyom.Desktop_Anchor) return Boolean;

  -- Shared incremental/recovery execution. False means placement is unavailable,
  -- not permission to show at a default position. Native failures propagate.
  function apply_position_target
    (self : in out Context'class; handle : Guiyom.Window_Handle;
     target : Guiyom.Window_Control.Position_Target) return Boolean;

  procedure request_active_focus
    (self      : in out Context;
     handle    : Guiyom.Window_Handle;
     timestamp : Long_Long_Integer := 0) is abstract;

  procedure present
    (self       : in out Context;
     handle     : Guiyom.Window_Handle;
     buffer_idx : Guiyom.Frame_Index) is abstract;

  function get_fd (self : Context) return Clair.IO.Descriptor is abstract;

  procedure dispatch_events (self : in out Context) is abstract;

  -- Re-arms backend-owned native event ingress after the Session releases
  -- capacity in its bounded event queue. Backends with no deferred ingress
  -- state need no action.
  procedure rearm_native_event_ingress (self : in out Context) is null;

  procedure request_shutdown (self : in out Context) is abstract;
  procedure sever_connection (self : in out Context) is abstract;

  procedure destroy_native_window
    (self           : in out Context;
     native_handle  : System.Address;
     device_context : System.Address) is abstract;

  procedure cleanup_deferred_resources (self : in out Context);
  procedure purge_deferred_resources (self : in out Context);

  function has_deferred_resources (self : Context) return Boolean;

  procedure send_wake_up_signal (self : in out Context'class);

  function get_owner_identity
    (self   : Context'class;
     handle : Guiyom.Window_Handle) return Guiyom.Window_Identity;

  function get_native_width
    (self   : Context'class;
     handle : Guiyom.Window_Handle)
  return Integer;
  function get_native_height
    (self   : Context'class;
     handle : Guiyom.Window_Handle)
  return Integer;

  procedure set_native_size
    (self   : in out Context'class;
     handle : Guiyom.Window_Handle;
     width  : Integer;
     height : Integer);

  procedure issue_surface_observation
    (self   : in out Context'class;
     handle : Guiyom.Window_Handle;
     display_scale : Guiyom.Rational_Scale;
     sequence : out
       Guiyom.Window_Control.Surface_Observation_Sequence);

  function capture_surface_observation_scale
    (self          : Context'class;
     handle        : Guiyom.Window_Handle;
     display_scale : out Guiyom.Rational_Scale) return Boolean;

  -- Existing resource owner retains one latest observation and one rejection.
  procedure qualify_surface_observation
    (self : in out Context'class; handle : Guiyom.Window_Handle;
     observation : in out Guiyom.Window_Surface_Observation);

  function admit_content_presentation
    (self : in out Context'class; handle : Guiyom.Window_Handle;
     revision : Guiyom.Window_Control.Control_Revision;
     proof : Guiyom.Window_Control.Content_Readiness) return Boolean;

  procedure clear_content_rejection
    (self : in out Context'class; handle : Guiyom.Window_Handle);

  -- EBRA only: concrete backends may use checked native geometry.
  function content_extent_matches
    (self : in out Context; handle : Guiyom.Window_Handle;
     expected : Guiyom.Physical_Size) return Boolean;

  procedure confirm_destruction
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Window_Control.Control_Revision);

  procedure ensure_current_display_exact_retirement
    (self     : in out Context;
     handle   : Guiyom.Window_Handle;
     revision : Guiyom.Window_Control.Control_Revision;
     result   : out Exact_Handle_Retirement_Result);

  procedure install_replacement_retirement_watermark
    (self       : in out Context;
     slot       : Slot_Index;
     generation : Interfaces.Unsigned_32;
     revision   : Guiyom.Window_Control.Control_Revision;
     result     : out Exact_Handle_Retirement_Result);

  procedure reap_orphaned_windows (self : in out Context);

  procedure restore_snapshot_resource
    (self           : in out Context;
     handle         : Guiyom.Window_Handle;
     owner_identity : Guiyom.Window_Identity;
     needs_creation : out Boolean);

  -- Installed native relationship metadata is separate from GUI modality.
  -- All native operations execute in the existing serialized Display boundary.
  procedure prepare_transient_for
    (self : in out Context'class;
     handle, transient_for : Guiyom.Window_Handle);
  procedure restore_transient_dependents
    (self : in out Guiyom.Display.Context'class;
     parent : Guiyom.Display.Resource_Lease);

  procedure detach_transient_dependents
    (self : in out Context'class; native_parent : System.Address);
  procedure apply_native_transient_for
    (self : in out Context;
     target, transient_for : Resource_Lease);

  procedure acquire_resource_lease
    (self   : Context'class;
     handle : Guiyom.Window_Handle;
     lease  : out Resource_Lease);

  function is_valid (lease : Resource_Lease) return Boolean;

  procedure release (lease : in out Resource_Lease);

  function native_handle (lease : Resource_Lease) return System.Address;

  function device_context (lease : Resource_Lease) return System.Address;

  function native_width (lease : Resource_Lease) return Integer;

  function native_height (lease : Resource_Lease) return Integer;

  -- Incremental visibility commands are accepted only when their revision is
  -- strictly newer than the last successfully applied control revision.
  function is_control_revision_newer
    (lease    : Resource_Lease;
     revision : Guiyom.Window_Control.Control_Revision)
     return Boolean;

  -- Recovery snapshots may reapply an equal revision to reconstruct lost
  -- physical state, but must not apply an older logical control state.
  function is_control_revision_stale
    (lease    : Resource_Lease;
     revision : Guiyom.Window_Control.Control_Revision)
     return Boolean;

  -- Must be called only after the corresponding native control operation has
  -- completed successfully.
  procedure commit_control_revision
    (lease    : Resource_Lease;
     revision : Guiyom.Window_Control.Control_Revision);

  function is_size_control_revision_newer
    (lease    : Resource_Lease;
     revision : Guiyom.Window_Control.Size_Control_Revision)
     return Boolean;

  function is_size_control_revision_stale
    (lease    : Resource_Lease;
     revision : Guiyom.Window_Control.Size_Control_Revision)
     return Boolean;

  procedure commit_size_control_revision
    (lease    : Resource_Lease;
     revision : Guiyom.Window_Control.Size_Control_Revision);

  function is_position_control_revision_newer
    (lease    : Resource_Lease;
     revision : Guiyom.Window_Control.Position_Control_Revision)
     return Boolean;

  procedure commit_position_control_revision
    (lease    : Resource_Lease;
     revision : Guiyom.Window_Control.Position_Control_Revision;
      ready : Boolean := True;
     kind : Guiyom.Window_Control.Position_Target_Kind :=
       Guiyom.Window_Control.Logical_Position);
  function position_is_ready
    (lease : Resource_Lease;
     required_revision : Guiyom.Window_Control.Position_Control_Revision;
     anchored : Boolean := False)
    return Boolean;


  function current_position_control_revision (lease : Resource_Lease)
    return Guiyom.Window_Control.Position_Control_Revision;

  function current_size_control_revision (lease : Resource_Lease)
     return Guiyom.Window_Control.Size_Control_Revision;

  procedure publish_surface_configuration
    (self          : in out Context'class;
     handle        : Guiyom.Window_Handle;
     configuration : Guiyom.Window_Control.Surface_Configuration;
     advanced      : out Boolean);

  procedure request_renderer_retry
    (lease                  : Resource_Lease;
     configuration_revision :
       Guiyom.Window_Control.Configuration_Revision;
     requested              : out Boolean);

  procedure begin_renderer_frame
    (lease                  : Resource_Lease;
     buffer_idx             : Guiyom.Frame_Index;
     configuration_revision :
       Guiyom.Window_Control.Configuration_Revision;
     accepted               : out Boolean);

  procedure commit_renderer_frame
    (lease                  : Resource_Lease;
     buffer_idx             : Guiyom.Frame_Index;
     configuration_revision :
       Guiyom.Window_Control.Configuration_Revision;
     target_generation      : Guiyom.Renderer.Render_Target_Generation;
     committed              : out Boolean);

  procedure begin_present_frame
    (lease      : in out Resource_Lease;
     buffer_idx : Guiyom.Frame_Index;
     accepted   : out Boolean);

  procedure end_present_frame (lease : in out Resource_Lease);

  procedure end_present_frame
    (lease                : in out Resource_Lease;
     renderer_retry_ready : out Boolean);

  function snapshot_present_frame
    (lease      : Resource_Lease;
     buffer_idx : Guiyom.Frame_Index) return Resource_Frame_Snapshot;

  procedure set_native_handle
    (lease : Resource_Lease;
     value : System.Address);

  procedure set_device_context
    (lease : Resource_Lease;
     value : System.Address);

  procedure create_renderer
    (lease  : Resource_Lease;
     width  : Integer;
     height : Integer);

  procedure set_native_size
    (lease  : Resource_Lease;
     width  : Integer;
     height : Integer);

  procedure clear_native_resource (lease : Resource_Lease);

  procedure free_renderer (lease : Resource_Lease);

  procedure resize_renderer_if_needed
    (lease  : Resource_Lease;
     width  : Integer;
     height : Integer;
     ready  : out Boolean);

  procedure draw_renderer_batch
    (lease             : Resource_Lease;
     batch             : Guiyom.Render_Commands.Batch;
     idx               : Guiyom.Frame_Index;
     target_generation : out Guiyom.Renderer.Render_Target_Generation);

  function snapshot_resource
    (self     : Context'class;
     handle   : Guiyom.Window_Handle;
     snapshot : out Resource_Snapshot) return Boolean;

  -- Latest resize observation and redraw obligation per Window resource.
  -- Realization is reserved exclusively to complete_window_creation; generic
  -- deferral must not replace its exact immutable completion evidence.
  -- Retired generations are discarded without acquiring new authority.
  procedure defer_window_event
    (self   : in out Context'class;
     handle : Guiyom.Window_Handle;
     ev     : Guiyom.Events.Event);

  -- Transfers one Display-observed render retry back to the Window repaint
  -- boundary without treating queue admission as ownership.
  procedure request_window_redraw
    (self   : in out Context'class;
     handle : Guiyom.Window_Handle);

  procedure flush_pending_events (self : in out Context'class);

  -- Re-arms backend-owned deferred event delivery after the Session has made
  -- capacity available in the bounded event queue.
  procedure rearm_deferred_event_delivery (self : in out Context'class);

  -- Returns the number of actual backend task exceptions observed by the
  -- display backend implementation.
  function get_backend_crash_count (self : Context) return Natural is (0);

  function get_callback_boundary_failure_count (self : Context)
  return Natural is (0);

  function get_fatal_notification_failure_count (self : Context)
  return Natural is (0);

  -- Records the first unacknowledged Display failure in owner-local sticky
  -- state. Queue notification is a processing hint and does not own failure.
  -- Factory-owned first acquisition, before publishing the instance or starting
  -- native work. The complete root is already owned; first preparation excludes
  -- queries. Controls remain stable across logical reuse until quiescent free.
  procedure prepare_control_storage (self : in out Context);

  procedure record_terminal_failure
    (self   : in out Context;
     code   : Integer;
     is_new : out Boolean);

  function get_terminal_failure (self : Context)
  return Terminal_Failure_Snapshot;

  function get_teardown_diagnostics (self : Context)
  return Teardown_Diagnostic_Snapshot
  is
      ((valid                   => False,
        capture_failed          => False,
        teardown_completed      => False,
        teardown_had_failure    => False,
        shutdown_attempt_count         => 0,
        shutdown_failure_count         => 0,
        initial_shutdown_failed        => False,
        factory_shutdown_attempt_count => 0,
        factory_shutdown_failure_count => 0,
        native_cleanup_code            => 0,
        cleanup_operation_count => 0,
        flip_drain_result       => 0,
        restore_attempted       => False,
        restore_succeeded       => False,
        restore_result          => 0,
        unreleased_present      => False));

  function capture_release_diagnostics (self : Context'class)
  return Release_Diagnostic_Snapshot;

  procedure acknowledge_terminal_failure
    (self       : in out Context;
     generation : Interfaces.Unsigned_64);

private

  -- Backend-neutral supported physical renderer-frame extent per axis. This is
  -- a representational/presentation compatibility bound, not a memory budget.
  -- Allocation policy must not infer an allowed byte count from this value.
  MAX_RENDER_FRAME_EXTENT : constant Integer := 16_384;

  procedure process_pending_presents (self : in out Context'class);

  -- Common teardown authority used by the public shutdown wrapper and by the
  -- rare backend task that must execute native window destruction on its owning
  -- thread. Idempotent after successful completion; retryable after failure.
  procedure finalize_common_shutdown (self : in out Context'class);

  type Window_Resource_Access is access all Window_Resource;


  MASK_COUNT : constant := (Guiyom.MAX_WINDOW_HANDLES + 63) / 64;
  type Mask_Index_Type is range 1 .. MASK_COUNT;

  type Atomic_Mask is new Interfaces.Unsigned_64;
  pragma atomic (Atomic_Mask);

  type Present_Slot_Array is array
    (Slot_Index range 1 .. Guiyom.MAX_WINDOW_HANDLES)
    of aliased Guiyom.Present_Slot_Word;

  type Mask_Array is array (Mask_Index_Type) of aliased Atomic_Mask;

  type Atomic_State is new Interfaces.Unsigned_64;
  pragma atomic (Atomic_State);

  type Reference_Count is mod 2**32;
  pragma atomic (Reference_Count);
  package Atomic_Ref_Ops is new System.Atomic_Operations.Modular_Arithmetic
    (Atomic_Type => Reference_Count);

  type Frame_Configuration_Revision_Array is array (Guiyom.Frame_Index)
    of Guiyom.Window_Control.Configuration_Revision;
  type Frame_Target_Generation_Array is array (Guiyom.Frame_Index)
    of Guiyom.Renderer.Render_Target_Generation;
  type Frame_Presentation_Array is array (Guiyom.Frame_Index) of Boolean;
  type Frame_Mutex_Array is array (Guiyom.Frame_Index) of Guiyom.Mutex;

  protected type Surface_Configuration_Gate is
    procedure initialize
      (configuration : Guiyom.Window_Control.Surface_Configuration);

    procedure publish
      (candidate : Guiyom.Window_Control.Surface_Configuration);

    procedure request_target_retry
      (candidate_revision :
         Guiyom.Window_Control.Configuration_Revision;
       requested          : out Boolean);

    procedure cancel_target_retry;

    procedure publish_target_generation
      (candidate_generation : Guiyom.Renderer.Render_Target_Generation);

    procedure invalidate_target_generation;

    procedure retire_target_generation (retired : out Boolean);

    function target_generation return Guiyom.Renderer.Render_Target_Generation;

    procedure begin_renderer_frame
      (buffer_idx             : Guiyom.Frame_Index;
       configuration_revision :
         Guiyom.Window_Control.Configuration_Revision;
       accepted               : out Boolean);

    procedure commit_renderer_frame
      (buffer_idx             : Guiyom.Frame_Index;
       configuration_revision :
         Guiyom.Window_Control.Configuration_Revision;
       target_generation      : Guiyom.Renderer.Render_Target_Generation;
       committed              : out Boolean);

    procedure begin_present_frame
      (buffer_idx : Guiyom.Frame_Index;
       accepted   : out Boolean);

    procedure end_present_frame
      (buffer_idx           : Guiyom.Frame_Index;
       renderer_retry_ready : out Boolean);

    function frame_is_presenting (buffer_idx : Guiyom.Frame_Index)
    return Boolean;

    function presenting_target_generation (buffer_idx : Guiyom.Frame_Index)
       return Guiyom.Renderer.Render_Target_Generation;

    function presenting_configuration (buffer_idx : Guiyom.Frame_Index)
       return Guiyom.Window_Control.Surface_Configuration;
  private
    current_revision :
      Guiyom.Window_Control.Configuration_Revision :=
        Guiyom.Window_Control.INITIAL_CONFIGURATION_REVISION;
    current_configuration :
      Guiyom.Window_Control.Surface_Configuration := (others => <>);
    last_retry_revision :
      Guiyom.Window_Control.Configuration_Revision :=
        Guiyom.Window_Control.INITIAL_CONFIGURATION_REVISION;
    pending_retry_revision :
      Guiyom.Window_Control.Configuration_Revision :=
        Guiyom.Window_Control.INITIAL_CONFIGURATION_REVISION;
    frame_revisions : Frame_Configuration_Revision_Array :=
      [others =>
         Guiyom.Window_Control.INITIAL_CONFIGURATION_REVISION];
    current_target_generation : Guiyom.Renderer.Render_Target_Generation :=
      Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION;
    frame_target_generations : Frame_Target_Generation_Array :=
      [others => Guiyom.Renderer.INITIAL_RENDER_TARGET_GENERATION];
    presenting_frames : Frame_Presentation_Array := [others => False];
  end Surface_Configuration_Gate;

  type Resource_Slot is record
    res                  : Window_Resource_Access := null;
    state                : Atomic_State := 0;
    generation_exhausted : Boolean := False;
    retirement_revision  : Guiyom.Window_Control.Control_Revision :=
      Guiyom.Window_Control.INITIAL_CONTROL_REVISION;
    last_surface_observation_sequence :
      Guiyom.Window_Control.Surface_Observation_Sequence :=
        Guiyom.Window_Control.INITIAL_SURFACE_OBSERVATION_SEQUENCE;
    last_surface_observation_scale : Guiyom.Rational_Scale := Guiyom.UNIT_SCALE;
    has_surface_observation_scale  : Boolean := False;
    surface_configuration :
      Guiyom.Window_Control.Surface_Configuration := (others => <>);
  end record;

  type Slot_Array is array (Slot_Index range 1 .. Guiyom.MAX_WINDOW_HANDLES)
    of Resource_Slot;

  type Deferred_Array is array (1 .. Guiyom.MAX_WINDOW_HANDLES)
    of Window_Resource_Access;

  type Deferred_Queue is record
    items : Deferred_Array := [others => null];
    count : Natural        := 0;
  end record;

  protected type Terminal_Failure_Control is
    procedure publish (code : Integer; is_new : out Boolean);
    procedure acknowledge (generation : Interfaces.Unsigned_64);
    function snapshot return Terminal_Failure_Snapshot;
  private
    value : Terminal_Failure_Snapshot := (others => <>);
    generation_exhausted : Boolean := False;
  end Terminal_Failure_Control;

  package Terminal_Failure_Storage is new Guiyom.Protected_Storage (Terminal_Failure_Control);


  type Context is abstract tagged limited record
    -- Session-owned transport is bound exactly once before backend startup.
    channels                : Guiyom.Display_Channels.Bundle_Access := null;
    -- Bound once by Session before startup; copied coordinate provenance only.
    anchor_source_session : System.Address := System.Null_Address;
    anchor_source_generation : Interfaces.Unsigned_64 := 0;
    creation_attempt_issuer : Interfaces.Unsigned_64 := 0;
    creation_reconciliation_hint : Boolean := False;
    renderer_factory        : Guiyom.Renderer_Factory.Factory_Access := null;
    raster_budget           : Guiyom.Raster_Allocation.Budget_Access := null;
    raster_budget_waiter    : Guiyom.Raster_Allocation.Waiter_Access := null;
    raster_budget_bound     : Boolean := False;
    pool                    : Slot_Array;
    next_free               : Slot_Index := 1;
    -- Serializes window slot allocation and destruction across Display threads.
    pool_mutex              : Guiyom.Mutex;
    deferred_resources      : Deferred_Queue;
    circuit_breaker_tripped : Boolean    := False;
    pragma atomic (circuit_breaker_tripped);
    present_slots           : Present_Slot_Array := [others => 0];
    pending_present_masks   : Mask_Array    := [others => 0];

    -- Cached work hint protected by pool_mutex.  The authoritative deferred
    -- lifecycle/redraw state remains in the per-Window slots below.
    pending_window_event_delivery : Boolean := False;
    pending_window_event_cursor : Slot_Index := 1;

    -- Set only after Resource_Pool finalization succeeds. The public shutdown
    -- wrapper uses this to make common teardown non-bypassable while permitting
    -- thread-affine backends to execute the common phase from their own task.
    common_shutdown_completed : Boolean := False;

    terminal_failure : Terminal_Failure_Storage.Owner;

    -- Aggregated scaling metrics synchronized with hardware and user settings.
    scales : Guiyom.Scale_Set := Guiyom.DEFAULT_SCALE;

    -- Bound once by the owning Session before backend startup.  Session
    -- lifetime strictly contains the Display instance lifetime, and a callback
    -- also receives the source Display address so a stale pre-reconnect source
    -- cannot mutate the replacement Session/editor state.
    native_text_owner    : System.Address := System.NULL_ADDRESS;
    native_text_callback : Native_Text_Commit_Callback := null;
    native_text_capture_callback :
      Native_Text_Target_Capture_Callback := null;
    native_text_apply_callback :
      Native_Text_Transaction_Callback := null;

    -- One backend-neutral Clipboard bridge is bound by the owning Session
    -- before backend startup.  Application callbacks never enter this object.
    clipboard_owner : System.Address := System.NULL_ADDRESS;
    clipboard_take_work : Guiyom.Protocol.Clipboard.Take_Work_Callback := null;
    clipboard_publish_completion :
      Guiyom.Protocol.Clipboard.Publish_Completion_Callback := null;
    clipboard_publish_changed :
      Guiyom.Protocol.Clipboard.Publish_Changed_Callback := null;
    clipboard_owned_text : Guiyom.Protocol.Clipboard.Text_Access := null;
  end record;

  type Window_Resource is limited record
    res_index      : Slot_Index := 0;
    generation     : Interfaces.Unsigned_32 := 0;
    ref_count      : aliased Reference_Count := 0;
    owner_identity : Guiyom.Window_Identity := Guiyom.NULL_WINDOW_IDENTITY;
    -- Immutable construction kind; permits exact scalar retirement after stop.
    construction_prepared : Boolean := False;
    -- Immutable per-creation qualification, not provider-wide capabilities.
    prepared_policy : Guiyom.Window_Creation_Policy := Guiyom.DEFAULT_WINDOW_CREATION_POLICY;
    prepared_source_display : System.Address := System.Null_Address;
    prepared_source_session : System.Address := System.Null_Address;
    prepared_source_generation : Interfaces.Unsigned_64 := 0;
    prepared_fixed_configuration : Boolean := False;
    prepared_closed : Admission_Flag_Access := null;
    -- Captured once per logical resource, retained across native reincarnation.
    creation_role_recorded : Boolean := False;
    creation_role : Guiyom.Window_Creation_Role := Guiyom.Ordinary_Window;
    creation_disposition : Native_Creation_State := Creation_Not_Attempted with Atomic;
    creation_attempt : Interfaces.Unsigned_64 := 0;
    creation_reconciliation_pending : Boolean := False;
    native_handle  : System.Address := System.NULL_ADDRESS;
    -- Conservative native teardown barrier, installed before an attempted
    -- relation change. It is not a native-success or logical-intent receipt.
    possible_native_transient_parent : System.Address := System.NULL_ADDRESS;
    device_context : System.Address := System.NULL_ADDRESS;
    renderer       : Guiyom.Renderer.Renderer_Access := null;
    renderer_factory : Guiyom.Renderer_Factory.Factory_Access := null;
    raster_budget : Guiyom.Raster_Allocation.Budget_Access := null;
    raster_budget_waiter : Guiyom.Raster_Allocation.Waiter_Access := null;
    renderer_raster_reservation : Guiyom.Raster_Allocation.Reservation;

    -- The protected gate orders configuration publication against active
    -- native presentation.  Per-frame mutexes prevent one raster slot from
    -- being reused while that slot is being presented without serializing
    -- rendering of unrelated frame slots for the same Surface.
    configuration_gate         : Surface_Configuration_Gate;
    frame_mutexes              : Frame_Mutex_Array;

    --  Dimensional constraints validated during presentation to avert tearing.
    native_width   : Integer := 0;
    native_height  : Integer := 0;

    last_control_revision :
      Guiyom.Window_Control.Control_Revision :=
        Guiyom.Window_Control.INITIAL_CONTROL_REVISION;

    last_size_control_revision :
      Guiyom.Window_Control.Size_Control_Revision :=
        Guiyom.Window_Control.INITIAL_SIZE_CONTROL_REVISION;

    last_position_control_revision :
      Guiyom.Window_Control.Position_Control_Revision :=
        Guiyom.Window_Control.INITIAL_POSITION_CONTROL_REVISION;
    position_ready : Boolean := True;
    position_kind : Guiyom.Window_Control.Position_Target_Kind :=
      Guiyom.Window_Control.Logical_Position;

    last_surface_observation : Guiyom.Window_Surface_Observation := (others => <>);
    has_surface_observation : Boolean := False;
    rejected_show_revision : Guiyom.Window_Control.Control_Revision := 0;

    -- [Asynchronous Retry] Local storage for critical lifecycle events
    pending_realize     : Guiyom.Events.Event
                        := (kind => Guiyom.Events.None, others => <>);
    has_pending_realize : Boolean := False;

    pending_resize : Guiyom.Events.Event
      := (kind => Guiyom.Events.Window_Resize, others => <>);
    has_pending_resize : Boolean := False;

    pending_redraw      : Guiyom.Events.Event
                        := (kind => Guiyom.Events.None, others => <>);
    has_pending_redraw  : Boolean := False;
  end record;

  type Resource_Lease is limited record
    res                       : Window_Resource_Access := null;
    active                    : Boolean := False;
    presentation_guard_held   : Boolean := False;
    presentation_guard_index  : Guiyom.Frame_Index := 0;
  end record;

end Guiyom.Display;
